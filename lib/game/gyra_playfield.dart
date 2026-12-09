import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:gyra/game/object_art.dart';
import 'package:gyra/game/playfield_palette.dart';
import 'package:gyra/game/presentation.dart';
import 'package:gyra/game/ring_layout.dart';
import 'package:gyra/rules/adaptive_pace.dart';
import 'package:gyra/rules/ball.dart';
import 'package:gyra/rules/landing.dart';
import 'package:gyra/rules/object_color.dart';
import 'package:gyra/rules/round.dart';
import 'package:gyra/rules/round_snapshot.dart';
import 'package:gyra/rules/tap_guard.dart';

export 'package:gyra/game/object_art.dart' show ObjectArt;

/// Short texts the playfield floats over the action. The shell passes
/// translated strings; the defaults are English.
class PlayfieldLabels {
  const PlayfieldLabels({
    this.perfect = 'CLUTCH!',
    this.fever = 'FEVER!',
    this.dodged = 'DEFUSED',
    this.coin = '+1 coin',
    this.swap = 'SWAP!',
  });

  final String perfect;
  final String fever;
  final String dodged;
  final String coin;

  /// Shown over two segments that are about to trade places.
  final String swap;
}

/// Flame playfield for one round of Gyra.
///
/// Drawing and pointer routing live here. Score, lives, and the ring live on
/// [round]. A tap on the right half turns the ring clockwise, a tap on the
/// left half counterclockwise. A long frame is clamped so one hitch cannot drop
/// every ball at once.
class GyraPlayfield extends FlameGame {
  GyraPlayfield({
    Round? round,
    Presentation? presentation,
    PlayfieldLabels labels = const PlayfieldLabels(),
  }) : this._(round ?? Round(), presentation ?? Presentation.classic, labels);

  GyraPlayfield._(this.round, this.presentation, this.labels)
    : style = PlayfieldStyle(presentation),
      hud = ValueNotifier<RoundSnapshot>(_capture(round));

  final Round round;
  final Presentation presentation;
  final PlayfieldStyle style;
  final PlayfieldLabels labels;

  /// Score, lives, and game over. The shell listens. The screen disposes it.
  final ValueNotifier<RoundSnapshot> hud;

  /// When true, arrows show which way to turn for the next ball.
  bool guide = false;

  /// When true (the system asked to reduce motion), the ring snaps to place
  /// and warnings do not shake or pulse.
  bool reduceMotion = false;

  static const double _maxFrameStep = 0.1;
  static const double _feedbackSeconds = 0.32;

  final TapGuard _taps = TapGuard();
  final Map<int, double> _spawnedAt = <int, double>{};
  final Map<ObjectColor, double> _positiveUntil = <ObjectColor, double>{};
  final Map<ObjectColor, double> _negativeUntil = <ObjectColor, double>{};

  RingLayout? _layout;
  double _layoutW = double.nan;
  double _layoutH = double.nan;
  int _layoutSegments = -1;
  int _layoutLanes = -1;
  double _clock = 0;
  double _missUntil = 0;
  double _shake = 0;
  int _seenEventSerial = 0;
  double _shownRotation = 0;
  double _swapAt = -10;

  /// Height of the ring's center as a share of the viewport. Eases toward
  /// the layout's target when a spoke from below arrives, so nothing jumps.
  double? _centerShare;

  double get clock => _clock;

  /// The ring's drawn rotation, in segments. It eases toward
  /// `round.rotation` so a turn reads as a spin.
  double get shownRotation => _shownRotation;

  /// The current layout for this viewport, segment count, and spokes.
  RingLayout get layout {
    final double width = hasLayout ? canvasSize.x : 0;
    final double height = hasLayout ? canvasSize.y : 0;
    final int segments = round.activeColors;
    final int lanes = round.lanes;
    final double target = RingLayout.centerShareFor(
      <int>[for (var i = 0; i < lanes; i++) round.laneSlot(i)],
    );
    final double share = _centerShare ??= target;
    final RingLayout? cached = _layout;
    if (cached != null &&
        _layoutW == width &&
        _layoutH == height &&
        _layoutSegments == segments &&
        _layoutLanes == lanes &&
        cached.centerShare == share) {
      return cached;
    }
    _layoutW = width;
    _layoutH = height;
    _layoutSegments = segments;
    _layoutLanes = lanes;
    return _layout = RingLayout(
      width,
      height,
      segments: segments,
      slots: <int>[for (var i = 0; i < lanes; i++) round.laneSlot(i)],
      centerShare: share,
    );
  }

  void _easeCenter(double dt) {
    final double target = RingLayout.centerShareFor(
      <int>[for (var i = 0; i < round.lanes; i++) round.laneSlot(i)],
    );
    final double? now = _centerShare;
    if (now == null || reduceMotion) {
      _centerShare = target;
      return;
    }
    final double next = now + (target - now) * math.min(1, dt * 4);
    _centerShare = (next - target).abs() < 0.001 ? target : next;
  }

  bool get showMissFlash => _clock < _missUntil;

  double get shakeOffset {
    if (_shake <= 0 || reduceMotion) {
      return 0;
    }
    return math.sin(_clock * 70) * 9 * _shake;
  }

  bool segmentPositive(ObjectColor color) =>
      _clock < (_positiveUntil[color] ?? 0);

  bool segmentNegative(ObjectColor color) =>
      _clock < (_negativeUntil[color] ?? 0);

  /// 0 to 1, how far a swap flash has faded. 1 when none is running.
  double get swapFlash => ((_clock - _swapAt) / 0.4).clamp(0.0, 1.0);

  @override
  Color backgroundColor() => presentation.backgroundBottom;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;
    world.add(_Backdrop());
    world.add(_Spokes());
    world.add(_Balls());
    world.add(_Ring());
    world.add(_Guide());
    world.add(_SwapCue());
    world.add(_TouchPad());
    round.begin();
    _noteSpawns();
    _publish();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout = null;
    for (final _TouchPad pad in world.children.whereType<_TouchPad>()) {
      pad.size.setFrom(size);
    }
  }

  @override
  void update(double dt) {
    if (round.isPaused) {
      super.update(0);
      return;
    }
    final double step = dt > _maxFrameStep ? _maxFrameStep : dt;
    if (step > 0) {
      _clock += step;
      if (_shake > 0) {
        _shake = math.max(0, _shake - step * 3);
      }
      _easeCenter(step);
      final double target = round.rotation.toDouble();
      if (reduceMotion) {
        _shownRotation = target;
      } else {
        final double k = math.min(1, step * 26);
        _shownRotation += (target - _shownRotation) * k;
        if ((target - _shownRotation).abs() < 0.002) {
          _shownRotation = target;
        }
      }
      if (!round.isGameOver) {
        final int serialBefore = round.eventSerial;
        final int unlockBefore = round.unlockSerial;
        final bool feverBefore = round.feverActive;
        final int swapBefore = round.swapSerial;
        final int warningBefore = round.swapWarningSerial;
        round.tick(step);
        _noteSpawns();
        if (round.swapSerial != swapBefore) {
          _swapAt = _clock;
        }
        _playLandings();
        if (round.eventSerial != serialBefore ||
            round.unlockSerial != unlockBefore ||
            round.swapSerial != swapBefore ||
            round.swapWarningSerial != warningBefore ||
            round.feverActive != feverBefore) {
          _publish();
        }
      }
    }
    super.update(step);
  }

  /// Turns the ring on the first down of [pointerId]. A repeated down for
  /// a held pointer is ignored; a second finger turns again at once.
  void pressSide(int pointerId, {required bool clockwise}) {
    if (!_taps.accept(pointerId)) {
      return;
    }
    turn(clockwise: clockwise);
  }

  /// Turns the ring one segment. Returns whether it moved.
  bool turn({required bool clockwise}) {
    final bool moved = round.turn(clockwise: clockwise);
    if (moved) {
      onTurn?.call();
    }
    return moved;
  }

  /// Called after every turn, for a click and a haptic tick.
  VoidCallback? onTurn;

  void releasePointer(int pointerId) {
    _taps.release(pointerId);
  }

  /// Freezes the round. False when it is not playing.
  bool pauseRound() {
    final bool paused = round.pause();
    if (paused) {
      _publish();
    }
    return paused;
  }

  /// Continues a paused round. False from any other status.
  bool resumeRound() {
    final bool resumed = round.resume();
    if (resumed) {
      _publish();
    }
    return resumed;
  }

  /// Pushes the current round numbers to the HUD after a booster or continue.
  void syncHud() {
    _noteSpawns();
    _publish();
  }

  /// New round in place: 0 points, full lives, a new opening ball.
  void restart({PaceConfig? pace}) {
    round.restart(pace: pace);
    _taps.clear();
    _positiveUntil.clear();
    _negativeUntil.clear();
    _missUntil = 0;
    _shake = 0;
    _spawnedAt.clear();
    _layout = null;
    _seenEventSerial = 0;
    _shownRotation = 0;
    _swapAt = -10;
    _centerShare = null;
    round.takeLandings();
    _noteSpawns();
    final List<_Transient> transient = world.children
        .whereType<_Transient>()
        .toList();
    for (final _Transient component in transient) {
      component.removeFromParent();
    }
    _publish();
  }

  void _playLandings() {
    final List<Landing> landings = round.takeLandings();
    if (landings.isEmpty || !hasLayout) {
      return;
    }
    final RingLayout frame = layout;
    for (final Landing landing in landings) {
      final Offset at = frame.landingPoint(landing.lane);
      final double until = _clock + _feedbackSeconds;
      if (!landing.correct) {
        _negativeUntil[landing.segment] = until;
        _missUntil = until;
        _shake = 1;
        world.add(
          _Burst(
            origin: at,
            color: PlayfieldPalette.coral,
            count: 10,
            power: 0.8,
          ),
        );
        _floatText('✕', at.dx, at.dy - 8, color: PlayfieldPalette.coral, size: 34);
        continue;
      }
      _positiveUntil[landing.segment] = until;
      if (landing.defused) {
        _floatText(
          labels.dodged,
          at.dx,
          at.dy - 10,
          color: PlayfieldPalette.mist,
          size: 18,
        );
        continue;
      }
      world.add(
        _Burst(
          origin: at,
          color: PlayfieldPalette.fill(landing.segment),
          count: landing.perfect || landing.milestone ? 18 : 11,
          power: landing.perfect ? 1.4 : 1,
        ),
      );
      final Offset label = frame.polar(
        frame.laneAngle(landing.lane),
        frame.outerRadius + frame.ballSize * 1.1,
      );
      _floatText(
        '+${landing.pointsAwarded}',
        label.dx,
        label.dy,
        color: round.feverActive
            ? PlayfieldPalette.gold
            : PlayfieldPalette.cream,
        size: 26,
      );
      var lift = 30.0;
      if (landing.perfect) {
        _floatText(
          labels.perfect,
          label.dx,
          label.dy - lift,
          color: PlayfieldPalette.gold,
          size: 18,
        );
        lift += 24;
      }
      if (landing.kind == ObjectKind.coin) {
        _floatText(
          labels.coin,
          label.dx,
          label.dy - lift,
          color: PlayfieldPalette.gold,
          size: 16,
        );
      }
      if (landing.milestone) {
        _floatText(
          'x${landing.multiplier}',
          frame.center.dx,
          frame.center.dy + 24,
          color: PlayfieldPalette.gold,
          size: 56,
          life: 0.8,
        );
      }
      if (landing.feverStarted) {
        _floatText(
          labels.fever,
          frame.width / 2,
          frame.height * 0.22,
          color: PlayfieldPalette.coral,
          size: 48,
          life: 1,
        );
      }
    }
  }

  void _floatText(
    String text,
    double x,
    double y, {
    required Color color,
    required double size,
    double life = 0.6,
  }) {
    if (!hasLayout) {
      return;
    }
    world.add(
      _FloatingText(
        text: text,
        x: x,
        y: y,
        color: color,
        size: size,
        life: life,
      ),
    );
  }

  void _noteSpawns() {
    final Set<int> live = <int>{};
    for (final Ball ball in round.objects) {
      live.add(ball.id);
      _spawnedAt.putIfAbsent(ball.id, () => _clock);
    }
    _spawnedAt.removeWhere((int id, double _) => !live.contains(id));
  }

  double _ballScale(int id) {
    final double age = _clock - (_spawnedAt[id] ?? _clock);
    final double t = (age / 0.22).clamp(0.0, 1.0);
    return 0.4 + 0.6 * _easeOutBack(t);
  }

  void _publish() {
    _seenEventSerial = round.eventSerial;
    final RoundSnapshot next = _capture(round);
    if (next == hud.value) {
      return;
    }
    hud.value = next;
  }

  /// Serial of the latest round event pushed to the HUD.
  int get publishedEventSerial => _seenEventSerial;
}

double _easeOutBack(double t) {
  const double c1 = 1.70158;
  const double c3 = c1 + 1;
  final double x = t - 1;
  return 1 + c3 * x * x * x + c1 * x * x;
}

RoundSnapshot _capture(Round round) {
  int? next;
  for (final milestone in round.config.combos.milestones) {
    if (milestone.streak > round.combo &&
        (next == null || milestone.streak < next)) {
      next = milestone.streak;
    }
  }
  return RoundSnapshot(
    score: round.score,
    lives: round.lives,
    startingLives: round.config.startingLives,
    isGameOver: round.isGameOver,
    combo: round.combo,
    multiplier: round.multiplier,
    isPaused: round.isPaused,
    milestonesReached: round.milestonesReached,
    eventSerial: round.eventSerial,
    lastEvent: round.lastEvent,
    lastEventMilestone: round.lastEventMilestone,
    lastEventPerfect: round.lastEventPerfect,
    slowMotion: round.slowMotionActive,
    difficultyStep: round.difficultyStep,
    fever: round.feverActive,
    activeColors: round.activeColors,
    lanes: round.lanes,
    unlockSerial: round.unlockSerial,
    lastUnlock: round.lastUnlock,
    lastUnlockedKind: round.lastUnlockedKind,
    nextMilestone: next,
    swapSerial: round.swapSerial,
    swapWarningSerial: round.swapWarningSerial,
    lastUnlockKey: round.lastUnlockKey,
    lastUnlockAnnounced: round.lastUnlockAnnounced,
  );
}

/// Marker for short-lived effects that a restart clears.
mixin _Transient on Component {}

/// Field gradient, a slow halo behind the ring, fever glow, and the red
/// edge flash after a mistake.
class _Backdrop extends Component with HasGameReference<GyraPlayfield> {
  _Backdrop() : super(priority: -1);

  final Paint _gradient = Paint();
  final Paint _glow = Paint();
  final Paint _halo = Paint();
  final Paint _motif = Paint();
  double _w = -1;
  double _h = -1;

  @override
  void render(Canvas canvas) {
    final double w = game.canvasSize.x;
    final double h = game.canvasSize.y;
    if (w <= 0 || h <= 0) {
      return;
    }
    if (_w != w || _h != h) {
      _w = w;
      _h = h;
      _gradient.shader = ui.Gradient.linear(Offset.zero, Offset(0, h), <Color>[
        game.presentation.background,
        game.presentation.backgroundBottom,
      ]);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _gradient);
    final RingLayout layout = game.layout;
    _halo.shader = ui.Gradient.radial(
      layout.center,
      layout.outerRadius * 2.4,
      <Color>[
        game.presentation.rail.withValues(alpha: 0.35),
        game.presentation.rail.withValues(alpha: 0),
      ],
    );
    canvas.drawCircle(layout.center, layout.outerRadius * 2.4, _halo);
    _drawMotif(canvas, w, h);
    if (game.round.feverActive) {
      final double pulse = 0.5 + 0.5 * math.sin(game.clock * 8);
      _glow
        ..color = PlayfieldPalette.gold.withValues(alpha: 0.18 + 0.14 * pulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14 + 6 * pulse;
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _glow);
    } else if (game.showMissFlash) {
      _glow
        ..color = PlayfieldPalette.coral.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18;
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _glow);
    }
  }

  void _drawMotif(Canvas canvas, double w, double h) {
    final BackgroundMotif motif = game.presentation.backgroundMotif;
    if (motif == BackgroundMotif.plain) {
      return;
    }
    _motif.color = game.presentation.motif.withValues(alpha: 0.12);
    if (motif == BackgroundMotif.dots) {
      const double step = 34;
      for (double y = 12; y < h; y += step) {
        final double shift = (y ~/ step).isEven ? 0 : step / 2;
        for (double x = 12 + shift; x < w; x += step) {
          canvas.drawCircle(Offset(x, y), 2, _motif);
        }
      }
      return;
    }
    // Rings: soft circles around the ring's center.
    final RingLayout layout = game.layout;
    _motif
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (
      double r = layout.outerRadius + 40;
      r < math.max(w, h);
      r += 46
    ) {
      canvas.drawCircle(layout.center, r, _motif);
    }
    _motif.style = PaintingStyle.fill;
  }
}

/// The tracks the balls fall down, with the last stretch (where a late turn
/// earns a clutch catch) lit.
class _Spokes extends Component with HasGameReference<GyraPlayfield> {
  _Spokes() : super(priority: 0);

  final Paint _track = Paint()..strokeCap = StrokeCap.round;
  final Paint _zone = Paint()..strokeCap = StrokeCap.round;
  final Paint _tick = Paint()..color = const Color(0x55FFF8EC);
  double _flow = 0;

  @override
  void update(double dt) {
    if (game.round.isGameOver || game.round.frozen || dt <= 0) {
      return;
    }
    _flow = (_flow + dt * game.round.fallSpeed) % 0.12;
  }

  @override
  void render(Canvas canvas) {
    final RingLayout layout = game.layout;
    if (layout.spokeLength <= 1) {
      return;
    }
    canvas.save();
    canvas.translate(game.shakeOffset, 0);
    final double width = layout.ballSize * 1.2;
    _track
      ..color = game.presentation.belt
      ..strokeWidth = width;
    _zone
      ..color = game.presentation.beltStripe
      ..strokeWidth = width;
    final double perfectFrom = game.round.config.perfectFrom;
    for (var lane = 0; lane < game.round.lanes; lane++) {
      final Offset start = layout.ballCenter(lane, 0);
      final Offset end = layout.ballCenter(lane, 1);
      final Offset zone = layout.ballCenter(lane, perfectFrom);
      canvas.drawLine(start, end, _track);
      canvas.drawLine(zone, end, _zone);
      // Small marks flowing toward the ring.
      for (double t = _flow; t < 1; t += 0.12) {
        final Offset at = layout.ballCenter(lane, t);
        canvas.drawCircle(at, 2.2, _tick);
      }
    }
    canvas.restore();
  }
}

class _Balls extends Component with HasGameReference<GyraPlayfield> {
  _Balls() : super(priority: 10);

  final Paint _trail = Paint();

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    if (round.objects.isEmpty) {
      return;
    }
    final RingLayout layout = game.layout;
    canvas.save();
    canvas.translate(game.shakeOffset, 0);
    final Ball? lead = round.lead;
    for (final Ball ball in round.objects) {
      final Offset at = layout.ballCenter(ball.lane, ball.position);
      final double s = layout.ballSize * game._ballScale(ball.id);
      if (identical(ball, lead) && ball.kind != ObjectKind.wild) {
        // The next ball to land gets a halo that says if the ring is ready.
        _trail.color = (ball.aligned
                ? PlayfieldPalette.cream
                : PlayfieldPalette.coral)
            .withValues(alpha: 0.28 + 0.12 * math.sin(game.clock * 10));
        canvas.drawCircle(at, s * 0.72, _trail);
      }
      ObjectArt.draw(
        canvas,
        Rect.fromCenter(center: at, width: s, height: s),
        ObjectShapeForBalls.of(game.presentation.objectShape),
        ball.color,
        ball.kind,
        alternate: ball.alternateColor,
        clock: game.clock,
      );
    }
    canvas.restore();
  }
}

/// Balls read as balls: the rounded-square default draws as a circle.
abstract final class ObjectShapeForBalls {
  static ObjectShape of(ObjectShape skin) =>
      skin == ObjectShape.rounded ? ObjectShape.circle : skin;
}

/// The color ring: one arc per segment, with the color's symbol, and a
/// notch on each slot a spoke points at.
class _Ring extends Component with HasGameReference<GyraPlayfield> {
  _Ring() : super(priority: 12);

  final Paint _arc = Paint()..style = PaintingStyle.stroke;
  final Paint _hub = Paint();
  final Paint _flash = Paint()..style = PaintingStyle.stroke;
  final Paint _notch = Paint()..color = PlayfieldPalette.cream;
  TextPainter? _combo;
  int _comboValue = -1;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    final RingLayout layout = game.layout;
    final List<ObjectColor> order = round.ringOrder;
    final int n = order.length;
    if (n == 0) {
      return;
    }
    canvas.save();
    canvas.translate(game.shakeOffset, 0);
    final Offset c = layout.center;
    final double seg = layout.segmentAngle;
    final bool slim = game.presentation.containerLook == ContainerLook.slim;
    final double band = slim ? layout.thickness * 0.62 : layout.thickness;
    final double gap = slim ? 0.08 : 0.04;
    final Rect circle = Rect.fromCircle(center: c, radius: layout.radius);
    final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
    for (var i = 0; i < n; i++) {
      final ObjectColor color = order[i];
      // Segment i is centered on slot (i + rotation), clockwise from the top.
      final double mid = (i + game.shownRotation) * seg;
      final double start = mid - seg / 2 + gap - math.pi / 2;
      final double sweep = seg - gap * 2;
      final bool warned =
          pending != null &&
          (pending.$1 == color || pending.$2 == color) &&
          !game.reduceMotion;
      final double wobble = warned ? math.sin(game.clock * 30) * 0.03 : 0;
      _arc
        ..strokeWidth = band + 6
        ..color = PlayfieldPalette.shade(color);
      canvas.drawArc(circle, start + wobble, sweep, false, _arc);
      _arc
        ..strokeWidth = band
        ..color = PlayfieldPalette.fill(color);
      canvas.drawArc(circle, start + wobble, sweep, false, _arc);
      final Offset mark = layout.polar(mid + wobble, layout.radius);
      ObjectArt.symbol(canvas, mark, band * 0.34, color);
      if (game.segmentPositive(color) || game.segmentNegative(color)) {
        _flash
          ..strokeWidth = band + 14
          ..color = (game.segmentPositive(color)
                  ? PlayfieldPalette.cream
                  : PlayfieldPalette.coral)
              .withValues(alpha: 0.45);
        canvas.drawArc(circle, start, sweep, false, _flash);
      }
      if (game.swapFlash < 1) {
        // Right after a swap every segment glows, so the eye catches it.
        _flash
          ..strokeWidth = band + 8
          ..color = PlayfieldPalette.gold.withValues(
            alpha: 0.4 * (1 - game.swapFlash),
          );
        canvas.drawArc(circle, start, sweep, false, _flash);
      }
    }
    // Hub.
    _hub.color = game.presentation.background;
    canvas.drawCircle(c, layout.innerRadius - 4, _hub);
    _hub.color = game.presentation.rail.withValues(alpha: 0.5);
    canvas.drawCircle(c, layout.innerRadius * 0.55, _hub);
    // Notches where the spokes meet the ring.
    for (var lane = 0; lane < round.lanes; lane++) {
      final double a = layout.laneAngle(lane);
      final Offset tip = layout.polar(a, layout.outerRadius + 2);
      final Offset left = layout.polar(a - 0.07, layout.outerRadius + 14);
      final Offset right = layout.polar(a + 0.07, layout.outerRadius + 14);
      canvas.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(left.dx, left.dy)
          ..lineTo(right.dx, right.dy)
          ..close(),
        _notch,
      );
    }
    // Combo count in the hub, unless a swap warning needs the space.
    if (round.combo >= 2 && round.pendingSwap == null) {
      if (_comboValue != round.combo) {
        _comboValue = round.combo;
        _combo = TextPainter(
          text: TextSpan(
            text: '${round.combo}',
            style: TextStyle(
              fontFamily: 'Roboto',
              color: round.feverActive
                  ? PlayfieldPalette.gold
                  : PlayfieldPalette.cream,
              fontSize: layout.innerRadius * 0.6,
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      }
      final TextPainter text = _combo!;
      text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
    }
    canvas.restore();
  }
}

/// Tutorial arrows: the side to tap for the next ball, or a check when the
/// ring is ready.
class _Guide extends Component with HasGameReference<GyraPlayfield> {
  _Guide() : super(priority: 30);

  final Paint _paint = Paint()..color = PlayfieldPalette.cream;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    if (!game.guide || round.isGameOver || round.isPaused) {
      return;
    }
    final Ball? lead = round.lead;
    if (lead == null) {
      return;
    }
    final RingLayout layout = game.layout;
    final int steps = round.stepsToCatch(lead);
    final double bob = game.reduceMotion ? 0 : math.sin(game.clock * 7) * 6;
    if (steps == 0) {
      _ring.color = PlayfieldPalette.cream.withValues(alpha: 0.8);
      final Offset at = layout.landingPoint(lead.lane);
      canvas.drawCircle(at, 12 + bob.abs(), _ring);
      return;
    }
    final bool right = steps > 0;
    final double y = layout.center.dy;
    final double x = right
        ? layout.center.dx + layout.outerRadius + 36 + bob
        : layout.center.dx - layout.outerRadius - 36 - bob;
    final double dir = right ? 1 : -1;
    final Path arrow = Path()
      ..moveTo(x + 22 * dir, y)
      ..lineTo(x - 2 * dir, y - 22)
      ..lineTo(x - 2 * dir, y - 9)
      ..lineTo(x - 22 * dir, y - 9)
      ..lineTo(x - 22 * dir, y + 9)
      ..lineTo(x - 2 * dir, y + 9)
      ..lineTo(x - 2 * dir, y + 22)
      ..close();
    _paint.color = PlayfieldPalette.cream.withValues(alpha: 0.92);
    canvas.drawPath(arrow, _paint);
  }
}

/// Warning over two segments about to trade places: a bright outline on
/// both and a label in the hub that fills as the moment nears.
class _SwapCue extends Component with HasGameReference<GyraPlayfield> {
  _SwapCue() : super(priority: 25);

  final Paint _outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.butt;
  final Paint _fill = Paint()
    ..color = PlayfieldPalette.gold
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round;
  TextPainter? _label;

  @override
  void render(Canvas canvas) {
    final Round round = game.round;
    final (ObjectColor, ObjectColor)? pending = round.pendingSwap;
    if (pending == null || round.isGameOver || round.isPaused) {
      return;
    }
    final RingLayout layout = game.layout;
    final List<ObjectColor> order = round.ringOrder;
    final double seg = layout.segmentAngle;
    final double pulse = game.reduceMotion
        ? 1
        : 0.5 + 0.5 * math.sin(game.clock * 12);
    _outline
      ..strokeWidth = layout.thickness + 16
      ..color = PlayfieldPalette.cream.withValues(alpha: 0.2 + 0.3 * pulse);
    final Rect circle = Rect.fromCircle(
      center: layout.center,
      radius: layout.radius,
    );
    for (final ObjectColor color in <ObjectColor>[pending.$1, pending.$2]) {
      final int i = order.indexOf(color);
      if (i < 0) {
        continue;
      }
      final double mid = (i + game.shownRotation) * seg;
      canvas.drawArc(
        circle,
        mid - seg / 2 - math.pi / 2,
        seg,
        false,
        _outline,
      );
    }
    final double warning = round.config.swapWarningSeconds;
    final double progress = (1 - round.swapWarningLeft / warning).clamp(
      0.0,
      1.0,
    );
    canvas.drawArc(
      Rect.fromCircle(
        center: layout.center,
        radius: layout.innerRadius * 0.55 + 6,
      ),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      _fill,
    );
    final TextPainter label = _label ??= TextPainter(
      text: TextSpan(
        text: game.labels.swap,
        style: const TextStyle(
          fontFamily: 'Roboto',
          color: PlayfieldPalette.cream,
          fontSize: 16,
          fontWeight: FontWeight.w900,
          shadows: <Shadow>[
            Shadow(
              color: Color(0xAA000000),
              offset: Offset(0, 2),
              blurRadius: 4,
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      layout.center - Offset(label.width / 2, label.height / 2),
    );
  }
}

/// Full-screen input: a tap on the right half turns the ring clockwise, on
/// the left half counterclockwise. Every finger counts, so fast players can
/// drum with both thumbs.
class _TouchPad extends PositionComponent
    with HasGameReference<GyraPlayfield>, TapCallbacks {
  _TouchPad() : super(priority: 100);

  @override
  void onMount() {
    super.onMount();
    size.setFrom(game.canvasSize);
  }

  @override
  bool containsLocalPoint(Vector2 point) => true;

  @override
  void onTapDown(TapDownEvent event) {
    game.pressSide(
      event.pointerId,
      clockwise: event.canvasPosition.x >= game.canvasSize.x / 2,
    );
  }

  @override
  void onTapUp(TapUpEvent event) => game.releasePointer(event.pointerId);

  @override
  void onTapCancel(TapCancelEvent event) =>
      game.releasePointer(event.pointerId);
}

class _Burst extends Component with _Transient {
  _Burst({
    required Offset origin,
    required Color color,
    required int count,
    double power = 1,
  }) : _paint = Paint()..color = color,
       _xs = List<double>.filled(count, origin.dx),
       _ys = List<double>.filled(count, origin.dy),
       _vx = List<double>.filled(count, 0),
       _vy = List<double>.filled(count, 0),
       _r = List<double>.filled(count, 0),
       _color = color,
       super(priority: 18) {
    final math.Random random = math.Random();
    for (var i = 0; i < count; i++) {
      final double a = 2 * math.pi * random.nextDouble();
      final double speed = (140 + random.nextDouble() * 160) * power;
      _vx[i] = math.cos(a) * speed;
      _vy[i] = math.sin(a) * speed;
      _r[i] = 3 + random.nextDouble() * 4;
    }
  }

  final Paint _paint;
  final Color _color;
  final List<double> _xs;
  final List<double> _ys;
  final List<double> _vx;
  final List<double> _vy;
  final List<double> _r;
  double _age = 0;
  static const double _life = 0.5;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    for (var i = 0; i < _xs.length; i++) {
      _vy[i] += 400 * dt;
      _xs[i] += _vx[i] * dt;
      _ys[i] += _vy[i] * dt;
    }
    if (_age >= _life) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double fade = (1 - _age / _life).clamp(0.0, 1.0);
    _paint.color = _color.withValues(alpha: fade);
    for (var i = 0; i < _xs.length; i++) {
      canvas.drawCircle(
        Offset(_xs[i], _ys[i]),
        _r[i] * (0.5 + fade * 0.5),
        _paint,
      );
    }
  }
}

class _FloatingText extends Component with _Transient {
  _FloatingText({
    required String text,
    required this.x,
    required this.y,
    required Color color,
    required double size,
    required this.life,
  }) : painter = TextPainter(
         text: TextSpan(
           text: text,
           style: TextStyle(
             fontFamily: 'Roboto',
             color: color,
             fontSize: size,
             fontWeight: FontWeight.w900,
             shadows: const <Shadow>[
               Shadow(
                 color: Color(0x88000000),
                 offset: Offset(0, 3),
                 blurRadius: 4,
               ),
             ],
           ),
         ),
         textDirection: TextDirection.ltr,
       )..layout(),
       super(priority: 20);

  final TextPainter painter;
  final double life;
  double x;
  double y;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    y -= 40 * dt;
    if (_age >= life) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final double t = (_age / 0.18).clamp(0.0, 1.0);
    final double pop = _easeOutBack(t);
    final double fade = _age > life * 0.6
        ? (1 - (_age - life * 0.6) / (life * 0.4)).clamp(0.0, 1.0)
        : 1;
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(pop.clamp(0.01, 2));
    if (fade < 1) {
      canvas.saveLayer(null, Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    }
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height));
    if (fade < 1) {
      canvas.restore();
    }
    canvas.restore();
  }
}
