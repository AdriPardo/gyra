import 'dart:math';

import 'package:gyra/rules/adaptive_pace.dart';
import 'package:gyra/rules/ball.dart';
import 'package:gyra/rules/difficulty.dart';
import 'package:gyra/rules/landing.dart';
import 'package:gyra/rules/object_color.dart';
import 'package:gyra/rules/round_config.dart';
import 'package:gyra/rules/round_event.dart';
import 'package:gyra/rules/round_result.dart';
import 'package:gyra/rules/round_transitions.dart';
import 'package:gyra/rules/spawn_schedule.dart';

export 'package:gyra/rules/round_transitions.dart' show RoundStatus;

/// One endless round of Gyra.
///
/// A ring of colored segments sits in the middle. Balls fall down spokes
/// toward it, and each lands on the segment that faces its spoke at that
/// moment. The player turns the ring one segment at a time ([turn]) so the
/// right color is there when the ball arrives. A wrong color spends a life and
/// clears the combo; at zero lives the round stops.
///
/// Slots are counted clockwise from the top. With `n` segments, the segment
/// facing slot `s` is `ringOrder[(s - rotation) mod n]`. Turning clockwise adds
/// one to [rotation].
///
/// Speed, spawn gap, segments, spokes, waves, special balls, and segment
/// swaps follow [RoundConfig.difficultySteps]. Paused time does not move
/// balls, spawn, or change lives and score.
class Round {
  Round({
    this.config = const RoundConfig(),
    Random? random,
    List<ObjectColor>? scriptedColors,
    Set<String>? knownNovelties,
  }) : _random = random ?? Random(),
       knownNovelties = knownNovelties ?? <String>{},
       _scriptedColors = scriptedColors == null
           ? null
           : List<ObjectColor>.of(scriptedColors),
       _schedule = SpawnSchedule(interval: config.spawnInterval),
       _difficulty = DifficultyCursor(
         fallSpeed: config.fallSpeed,
         spawnInterval: config.spawnInterval,
         steps: config.difficultySteps,
         colors: config.openingColors.clamp(2, ObjectColor.values.length),
         lanes: config.openingLanes.clamp(1, maxLanes),
       ),
       _pace = AdaptivePace(config.pace),
       _order = ObjectColor.values.sublist(
         0,
         config.openingColors.clamp(2, ObjectColor.values.length),
       ),
       score = 0,
       lives = config.startingLives,
       _status = RoundStatus.playing;

  final RoundConfig config;
  final Random _random;

  /// Novelties the player has already been shown a banner for, by
  /// [noveltyKey]. Only the first time ever gets the freeze and the banner.
  final Set<String> knownNovelties;
  final List<ObjectColor>? _scriptedColors;
  final SpawnSchedule _schedule;
  final DifficultyCursor _difficulty;
  AdaptivePace _pace;
  final List<Ball> _balls = <Ball>[];
  final List<ScoreMark> _scoreMarks = <ScoreMark>[];
  final List<Landing> _landings = <Landing>[];

  /// Ring segments in clockwise order, before [rotation].
  final List<ObjectColor> _order;
  double _nextSwapAt = double.infinity;
  double _swapsStartedAt = 0;
  double _swapWarnUntil = -1;
  (ObjectColor, ObjectColor)? _pendingSwap;

  /// Real playing time before which nothing new may arrive.
  double _calmUntil = -1;

  int score;
  int lives;
  RoundStatus _status;
  int _nextId = 1;
  int _scriptIndex = 0;
  bool _started = false;

  /// Clockwise turns so far. Only its value modulo the segment count matters.
  int rotation = 0;

  /// Turns made this round, in either direction.
  int turns = 0;

  int combo = 0;
  int bestCombo = 0;
  int cleanStreak = 0;
  int bestCleanStreak = 0;
  int mistakes = 0;
  int objectsSorted = 0;
  int perfectSorts = 0;
  int bombsDodged = 0;
  int coinsCollected = 0;
  int feversReached = 0;
  double elapsed = 0;
  int eventSerial = 0;
  int milestonesReached = 0;
  RoundEvent lastEvent = RoundEvent.none;
  bool lastEventMilestone = false;
  bool lastEventPerfect = false;
  bool secondChanceUsed = false;
  bool continueUsed = false;

  /// Increments each time two segments trade places.
  int swapSerial = 0;

  /// Increments each time a swap is announced.
  int swapWarningSerial = 0;

  /// Increments each time the schedule adds a segment, a spoke, or a kind.
  int unlockSerial = 0;
  RoundUnlock lastUnlock = RoundUnlock.none;
  ObjectKind? lastUnlockedKind;

  /// [noveltyKey] of the latest unlock, or null.
  String? lastUnlockKey;

  /// True when the latest unlock was new to the player and deserves a
  /// banner; false when it arrived quietly.
  bool lastUnlockAnnounced = false;

  final List<int> _sortedByColor = List<int>.filled(
    ObjectColor.values.length,
    0,
  );

  double _slowUntil = -1;
  double _feverUntil = -1;
  ObjectColor? _forcedColor;
  ObjectKind? _forcedKind;
  int _lastLane = 0;
  double _freezeLeft = 0;
  double _graceUntil = -1;

  /// Lives lost so far, by cause. Gyra has no taps that can be wrong, so a
  /// wrong color counts as a miss.
  int livesLostToMisses = 0;
  int livesLostToWrongTaps = 0;
  int livesLostToBombs = 0;

  RoundStatus get status => _status;

  bool get isGameOver => _status == RoundStatus.gameOver;

  bool get isPaused => _status == RoundStatus.paused;

  bool get slowMotionActive => elapsed < _slowUntil;

  /// True while nothing falls, for a first-time announcement.
  bool get frozen => _freezeLeft > 0;

  /// Seconds of the current freeze left, or 0.
  double get freezeLeft => _freezeLeft;

  bool get feverActive => elapsed < _feverUntil;

  /// Seconds of fever left, or 0.
  double get feverLeft => feverActive ? _feverUntil - elapsed : 0;

  /// Fall speed of spoke 0 right now, including slow motion.
  double get fallSpeed {
    final double scheduled =
        _difficulty.fallSpeed *
        speedMultiplier *
        _pace.config.startSpeed *
        _pace.speedFactor;
    if (!slowMotionActive) {
      return scheduled;
    }
    return scheduled * config.slowMotionFactor;
  }

  /// Fall speed of [lane] right now, including slow motion.
  double laneSpeed(int lane) => fallSpeed * config.laneFactor(lane);

  /// How much faster than the opening balls fall now, from the endless
  /// speed growth alone. 1 at the start, 2 after 200 s of schedule.
  double get speedMultiplier => 1 + config.speedGrowth * _pace.clock;

  /// Fall speed now as a multiple of a new player's opening speed: the
  /// faster start times the endless growth, without slow motion or relief.
  double get topSpeed => _pace.config.startSpeed * speedMultiplier;

  /// Gap between spawns right now, including any relief after a mistake.
  double get spawnInterval {
    final double grown =
        _difficulty.spawnInterval / (1 + config.gapGrowth * _pace.clock);
    final double floor = min(
      config.minSpawnInterval,
      _difficulty.spawnInterval,
    );
    return max(floor, grown) * _pace.gapFactor;
  }

  /// Most balls that can arrive together, one per spoke.
  int get wave => min(_difficulty.wave, lanes);

  /// How many segments the ring has.
  int get activeColors => _difficulty.colors;

  /// The active colors, in declaration order.
  List<ObjectColor> get colors =>
      ObjectColor.values.sublist(0, _difficulty.colors);

  /// Ring segments clockwise, ignoring [rotation]. Equal to [colors] until
  /// the first swap.
  List<ObjectColor> get ringOrder => List<ObjectColor>.unmodifiable(_order);

  /// [rotation] reduced to 0 until the segment count.
  int get turnIndex => _mod(rotation, _order.length);

  /// Segment facing [slot] (clockwise from the top) at [rotation], or at
  /// [atRotation] when given.
  ObjectColor segmentAt(int slot, {int? atRotation}) {
    final int n = _order.length;
    return _order[_mod(slot - (atRotation ?? rotation), n)];
  }

  /// Slot of [color]'s segment right now, or -1 when it is not on the ring.
  int slotOf(ObjectColor color) {
    final int index = _order.indexOf(color);
    return index < 0 ? -1 : _mod(index + rotation, _order.length);
  }

  /// The slot spoke [lane] points at. Spokes spread evenly around the ring,
  /// starting at the top.
  int laneSlot(int lane) {
    final int n = _order.length;
    final int count = max(1, lanes);
    return ((lane * n) / count).round() % n;
  }

  /// True once the schedule has turned segment swaps on.
  bool get swapsActive => _difficulty.swaps;

  /// The two segments about to trade places, or null.
  (ObjectColor, ObjectColor)? get pendingSwap => _pendingSwap;

  /// Seconds left before the announced swap, or 0.
  double get swapWarningLeft =>
      _pendingSwap == null ? 0 : max(0, _swapWarnUntil - elapsed);

  /// How many spokes drop balls.
  int get lanes => _difficulty.lanes;

  /// Special kinds that may spawn now.
  Set<ObjectKind> get unlockedKinds => _difficulty.unlocked;

  /// Seconds of the difficulty schedule played, including any head start.
  double get difficultyClock => _pace.clock;

  /// How fast the schedule is playing right now, relative to real time.
  double get pace => _pace.pace;

  /// How many difficulty steps have been applied.
  int get difficultyStep => _difficulty.applied;

  int get multiplier => config.combos.multiplierFor(combo);

  /// Correct catches of [color] this round.
  int sortedOf(ObjectColor color) => _sortedByColor[color.index];

  /// Balls currently falling, oldest spawn first.
  ///
  /// The list is live. Do not add, remove, or reorder it.
  List<Ball> get objects => _balls;

  /// Seconds until [ball] lands at the current speed.
  double timeToLand(Ball ball) {
    final double speed = laneSpeed(ball.lane);
    if (speed <= 0) {
      return double.infinity;
    }
    return max(0, 1 - ball.position) / speed;
  }

  /// The ball that lands next, or null when none is falling.
  Ball? get lead {
    Ball? best;
    double bestTime = double.infinity;
    for (final Ball ball in _balls) {
      final double time = timeToLand(ball);
      if (best == null ||
          time < bestTime ||
          (time == bestTime && ball.id < best.id)) {
        best = ball;
        bestTime = time;
      }
    }
    return best;
  }

  /// Whether [ball] would be caught correctly with the ring at [atRotation]
  /// (default: as it stands).
  bool catches(Ball ball, {int? atRotation}) {
    final ObjectColor segment = segmentAt(
      laneSlot(ball.lane),
      atRotation: atRotation,
    );
    return switch (ball.kind) {
      ObjectKind.wild => true,
      ObjectKind.bomb => segment != ball.color,
      _ => segment == ball.color,
    };
  }

  /// Fewest turns that catch [ball]: positive is clockwise, negative is
  /// counterclockwise, 0 when it is already caught. Ties go clockwise.
  int stepsToCatch(Ball ball) {
    final int n = _order.length;
    for (var d = 0; d <= n ~/ 2; d++) {
      if (catches(ball, atRotation: rotation + d)) {
        return d;
      }
      if (catches(ball, atRotation: rotation - d)) {
        return -d;
      }
    }
    return 0;
  }

  /// Landings since the last call, oldest first. The playfield drains these
  /// for effects.
  List<Landing> takeLandings() {
    final List<Landing> out = List<Landing>.of(_landings);
    _landings.clear();
    return out;
  }

  /// Places the opening ball and arms the spawn clock.
  void begin() {
    if (_started || isGameOver) {
      return;
    }
    _started = true;
    spawn();
  }

  /// Starts a fresh round: 0 points, full lives, combo cleared, opening speed.
  /// [pace] replaces the pace settings, so a new round can follow the
  /// player's latest results.
  void restart({PaceConfig? pace}) {
    if (pace != null) {
      _pace = AdaptivePace(pace);
    }
    score = 0;
    lives = config.startingLives;
    _status = RoundStatus.playing;
    _freezeLeft = 0;
    _graceUntil = -1;
    livesLostToMisses = 0;
    livesLostToWrongTaps = 0;
    livesLostToBombs = 0;
    _balls.clear();
    _landings.clear();
    _scoreMarks.clear();
    _schedule.reset(interval: config.spawnInterval);
    _pace.reset();
    _difficulty.reset(
      fallSpeed: config.fallSpeed,
      spawnInterval: config.spawnInterval,
    );
    _order
      ..clear()
      ..addAll(ObjectColor.values.sublist(0, _difficulty.colors));
    rotation = 0;
    turns = 0;
    _nextSwapAt = double.infinity;
    _swapsStartedAt = 0;
    _swapWarnUntil = -1;
    _pendingSwap = null;
    _calmUntil = -1;
    swapSerial = 0;
    swapWarningSerial = 0;
    _scriptIndex = 0;
    _started = false;
    combo = 0;
    bestCombo = 0;
    cleanStreak = 0;
    bestCleanStreak = 0;
    mistakes = 0;
    objectsSorted = 0;
    perfectSorts = 0;
    bombsDodged = 0;
    coinsCollected = 0;
    feversReached = 0;
    elapsed = 0;
    eventSerial = 0;
    milestonesReached = 0;
    lastEvent = RoundEvent.none;
    lastEventMilestone = false;
    lastEventPerfect = false;
    secondChanceUsed = false;
    continueUsed = false;
    unlockSerial = 0;
    lastUnlock = RoundUnlock.none;
    lastUnlockedKind = null;
    lastUnlockKey = null;
    lastUnlockAnnounced = false;
    _sortedByColor.fillRange(0, _sortedByColor.length, 0);
    _slowUntil = -1;
    _feverUntil = -1;
    _forcedColor = null;
    _forcedKind = null;
    _lastLane = 0;
    begin();
  }

  /// Freezes time. False when the round is not playing.
  bool pause() {
    if (!RoundTransitions.canPause(_status)) {
      return false;
    }
    _status = RoundStatus.paused;
    return true;
  }

  /// Continues a paused round. False from playing or game over.
  bool resume() {
    if (!RoundTransitions.canResume(_status)) {
      return false;
    }
    _status = RoundStatus.playing;
    return true;
  }

  /// Restores one life, once, while the round is still playing.
  bool restoreOneLife() {
    if (_status != RoundStatus.playing || secondChanceUsed) {
      return false;
    }
    if (lives <= 0 || lives >= config.startingLives) {
      return false;
    }
    secondChanceUsed = true;
    lives += 1;
    return true;
  }

  /// Slows the fall until [seconds] of playing time pass. A second call
  /// while it is already running does nothing, so one charge cannot stack.
  bool startSlowMotion({double? seconds}) {
    if (_status != RoundStatus.playing || slowMotionActive) {
      return false;
    }
    final double duration = seconds ?? config.slowMotionSeconds;
    if (duration <= 0) {
      return false;
    }
    _slowUntil = elapsed + duration;
    return true;
  }

  /// Returns from game over with one life, once. Score and combo stay.
  bool continueOnce() {
    if (!RoundTransitions.canContinue(_status) || continueUsed) {
      return false;
    }
    continueUsed = true;
    lives = 1;
    _status = RoundStatus.playing;
    // The ball that ended the round is gone; give the player a clear sky.
    _balls.removeWhere((Ball ball) => ball.position > 0.6);
    return true;
  }

  /// Ends the grace window that follows a lost life, so the next wrong
  /// landing costs a life again. For tests and balance tools.
  void endGrace() => _graceUntil = -1;

  /// Turns the ring one segment: [clockwise] true moves every segment one
  /// slot clockwise. Ignored while paused, frozen, or over. Returns whether
  /// the ring moved.
  bool turn({required bool clockwise}) {
    if (_status != RoundStatus.playing || frozen) {
      return false;
    }
    rotation += clockwise ? 1 : -1;
    turns += 1;
    _realign();
    return true;
  }

  /// Puts one ball on a spoke. Returns null when the round is over or paused.
  ///
  /// With no [kind], a special kind may be rolled when the schedule has
  /// unlocked one. With no [color], the color is random but never asks for
  /// two ring positions at once (see [RoundConfig.conflictWindow]).
  Ball? spawn({
    ObjectColor? color,
    double position = 0,
    ObjectKind? kind,
    int? lane,
  }) {
    if (_status != RoundStatus.playing) {
      return null;
    }
    final int resolvedLane = (lane ?? _nextLane()).clamp(0, lanes - 1);
    final ObjectKind resolvedKind = kind ?? _nextKind();
    final double start = position < 0 ? 0 : position;
    final ObjectColor resolvedColor =
        color ?? _fairColor(resolvedLane, start, resolvedKind);
    final Ball ball = Ball(
      id: _nextId,
      color: resolvedColor,
      kind: resolvedKind,
      lane: resolvedLane,
      position: start,
      alternateColor: resolvedKind == ObjectKind.chameleon
          ? _otherColor(resolvedColor)
          : null,
    );
    _nextId += 1;
    ball.aligned = catches(ball);
    ball.alignedAt = start;
    _balls.add(ball);
    return ball;
  }

  /// Moves the balls, resolves the ones that reached the ring, then spawns.
  void tick(double dt) {
    if (_status != RoundStatus.playing || dt <= 0) {
      return;
    }
    if (_freezeLeft > 0) {
      _freezeLeft = max(0, _freezeLeft - dt);
      return;
    }
    elapsed += dt;
    final double intervalBefore = spawnInterval;
    // One new thing at a time: nothing new during a swap warning or while
    // the last novelty is still settling in.
    final bool calm = elapsed >= _calmUntil && _pendingSwap == null;
    _difficulty.catchUp(
      _pace.advance(dt, lives: lives, startingLives: config.startingLives),
      maxNovelties: calm ? 1 : 0,
    );
    if (_difficulty.fresh.any((DifficultyStep step) => step.isNovelty)) {
      _calmUntil = elapsed + config.noveltyGap;
    }
    if (spawnInterval != intervalBefore) {
      _schedule.retarget(spawnInterval);
    }
    _noteUnlocks();
    if (frozen) {
      return;
    }
    _advanceSwaps();
    var switched = false;
    for (final Ball ball in _balls) {
      ball.position += laneSpeed(ball.lane) * dt;
      if (ball.kind == ObjectKind.chameleon &&
          !ball.switched &&
          ball.position >= config.chameleonSwitchAt) {
        ball.switched = true;
        ball.color = ball.alternateColor ?? ball.color;
        switched = true;
      }
    }
    if (switched) {
      _realign();
    }
    _resolveLandings();
    if (isGameOver) {
      return;
    }
    final int due = _schedule.advance(dt);
    for (var i = 0; i < due; i++) {
      _spawnWave();
    }
  }

  RoundResult toResult({String mode = 'endless'}) {
    return RoundResult(
      score: score,
      bestCombo: bestCombo,
      bestCleanStreak: bestCleanStreak,
      mistakes: mistakes,
      objectsSorted: objectsSorted,
      durationSeconds: elapsed,
      difficultyStep: difficultyStep,
      difficultyClock: _pace.clock,
      averagePace: _pace.averagePace,
      topSpeed: topSpeed,
      livesLostToMisses: livesLostToMisses,
      livesLostToWrongTaps: livesLostToWrongTaps,
      livesLostToBombs: livesLostToBombs,
      scoreMarks: List<ScoreMark>.of(_scoreMarks),
      gameOver: isGameOver,
      perfectSorts: perfectSorts,
      bombsDodged: bombsDodged,
      coinsCollected: coinsCollected,
      feversReached: feversReached,
      sortedByColor: List<int>.unmodifiable(_sortedByColor),
      mode: mode,
    );
  }

  /// Stable name of what [step] adds, such as `color_4` or `lane_2`, or null
  /// for a step that only changes speed or spawn gap.
  String? noveltyKey(DifficultyStep step) {
    final int? colors = step.colors;
    final int? lanes = step.lanes;
    final int? wave = step.wave;
    final ObjectKind? kind = step.unlock;
    if (colors != null) {
      return 'color_$colors';
    }
    if (lanes != null) {
      return 'lane_$lanes';
    }
    if (wave != null) {
      return 'wave_$wave';
    }
    if (kind != null) {
      return 'kind_${kind.name}';
    }
    if (step.swaps) {
      return 'swaps';
    }
    return null;
  }

  void _realign() {
    for (final Ball ball in _balls) {
      final bool now = catches(ball);
      if (now && !ball.aligned) {
        ball.alignedAt = ball.position;
      }
      ball.aligned = now;
    }
  }

  void _resolveLandings() {
    while (!isGameOver) {
      Ball? landed;
      for (final Ball ball in _balls) {
        if (ball.position >= 1 &&
            (landed == null || ball.position > landed.position)) {
          landed = ball;
        }
      }
      if (landed == null) {
        break;
      }
      _balls.remove(landed);
      _land(landed);
    }
    if (isGameOver) {
      _balls.removeWhere((Ball ball) => ball.position >= 1);
    }
  }

  void _land(Ball ball) {
    final ObjectColor segment = segmentAt(laneSlot(ball.lane));
    if (!catches(ball)) {
      final bool costLife = _registerMistake(
        bomb: ball.kind == ObjectKind.bomb,
      );
      _landings.add(
        Landing(
          verdict: LandingVerdict.wrong,
          color: ball.color,
          segment: segment,
          kind: ball.kind,
          lane: ball.lane,
          costLife: costLife,
        ),
      );
      return;
    }
    if (ball.kind == ObjectKind.bomb) {
      bombsDodged += 1;
      _pace.noteDodge();
      score += config.dodgePoints;
      _scoreMarks.add(ScoreMark(score: score, elapsedSeconds: elapsed));
      lastEvent = RoundEvent.dodged;
      lastEventMilestone = false;
      lastEventPerfect = false;
      eventSerial += 1;
      _landings.add(
        Landing(
          verdict: LandingVerdict.correct,
          color: ball.color,
          segment: segment,
          kind: ball.kind,
          lane: ball.lane,
          pointsAwarded: config.dodgePoints,
          multiplier: multiplier,
        ),
      );
      return;
    }
    _landings.add(_scoreCorrect(ball, segment));
  }

  Landing _scoreCorrect(Ball ball, ObjectColor segment) {
    combo += 1;
    if (combo > bestCombo) {
      bestCombo = combo;
    }
    cleanStreak += 1;
    if (cleanStreak > bestCleanStreak) {
      bestCleanStreak = cleanStreak;
    }
    objectsSorted += 1;
    _sortedByColor[segment.index] += 1;
    var feverStarted = false;
    if (config.feverEvery > 0 && combo % config.feverEvery == 0) {
      _feverUntil = elapsed + config.feverSeconds;
      feversReached += 1;
      feverStarted = true;
    }
    final bool perfect =
        ball.kind != ObjectKind.wild && ball.alignedAt >= config.perfectFrom;
    if (perfect) {
      perfectSorts += 1;
    }
    _pace.noteCorrect(perfect: perfect);
    if (ball.kind == ObjectKind.coin) {
      coinsCollected += 1;
    }
    final int nextMultiplier = config.combos.multiplierFor(combo);
    var base = config.pointsPerCorrect + (perfect ? config.perfectBonus : 0);
    if (ball.kind == ObjectKind.wild) {
      base *= config.wildMultiplier;
    }
    var points = base * nextMultiplier;
    if (feverActive) {
      points *= config.feverMultiplier;
    }
    final bool milestone = config.combos.isMilestone(combo);
    score += points;
    if (milestone) {
      milestonesReached += 1;
    }
    _scoreMarks.add(ScoreMark(score: score, elapsedSeconds: elapsed));
    lastEvent = RoundEvent.correct;
    lastEventMilestone = milestone;
    lastEventPerfect = perfect;
    eventSerial += 1;
    return Landing(
      verdict: LandingVerdict.correct,
      color: ball.color,
      segment: segment,
      kind: ball.kind,
      lane: ball.lane,
      pointsAwarded: points,
      multiplier: nextMultiplier,
      milestone: milestone,
      perfect: perfect,
      feverStarted: feverStarted,
    );
  }

  /// Announces a swap when one is due, and makes it when the warning ends.
  void _advanceSwaps() {
    if (!swapsActive || activeColors < 3) {
      return;
    }
    final (ObjectColor, ObjectColor)? pending = _pendingSwap;
    if (pending != null) {
      if (elapsed < _swapWarnUntil) {
        return;
      }
      final int a = _order.indexOf(pending.$1);
      final int b = _order.indexOf(pending.$2);
      if (a >= 0 && b >= 0) {
        _order[a] = pending.$2;
        _order[b] = pending.$1;
        swapSerial += 1;
        _realign();
      }
      _pendingSwap = null;
      final double since = _pace.clock - _swapsStartedAt;
      _nextSwapAt =
          _pace.clock +
          max(config.minSwapGap, config.swapGap - config.swapGapShrink * since);
      return;
    }
    if (_pace.clock < _nextSwapAt || elapsed < _calmUntil) {
      return;
    }
    final int first;
    final int second;
    if (swapSerial < config.gentleSwaps) {
      // Neighbors first: the shortest move to follow.
      first = _random.nextInt(_order.length);
      second = (first + 1) % _order.length;
    } else {
      first = _random.nextInt(_order.length);
      second = (first + 1 + _random.nextInt(_order.length - 1)) % _order.length;
    }
    _pendingSwap = (_order[first], _order[second]);
    _swapWarnUntil = elapsed + config.swapWarningSeconds;
    swapWarningSerial += 1;
  }

  void _noteUnlocks() {
    var grew = false;
    for (final ObjectColor color in colors) {
      if (!_order.contains(color)) {
        // A new segment joins just counterclockwise of the top.
        _order.add(color);
        grew = true;
      }
    }
    if (grew) {
      _realign();
    }
    for (final DifficultyStep step in _difficulty.fresh) {
      final String? key = noveltyKey(step);
      if (key != null) {
        lastUnlockKey = key;
        lastUnlockAnnounced = knownNovelties.add(key);
      }
      if (lastUnlockAnnounced &&
          (step.colors != null ||
              step.lanes != null ||
              step.wave != null ||
              step.swaps)) {
        // Only something never seen before stops the fall for a banner.
        _freezeLeft = config.unlockFreezeSeconds;
      }
      if (step.colors != null) {
        lastUnlock = RoundUnlock.color;
        lastUnlockedKind = null;
        _forcedColor = ObjectColor.values[activeColors - 1];
        unlockSerial += 1;
      } else if (step.lanes != null) {
        lastUnlock = RoundUnlock.lane;
        lastUnlockedKind = null;
        unlockSerial += 1;
        _realign();
      } else if (step.wave != null) {
        lastUnlock = RoundUnlock.wave;
        lastUnlockedKind = null;
        unlockSerial += 1;
      } else if (step.unlock != null) {
        lastUnlock = RoundUnlock.kind;
        lastUnlockedKind = step.unlock;
        _forcedKind = step.unlock;
        unlockSerial += 1;
      } else if (step.swaps) {
        lastUnlock = RoundUnlock.swap;
        lastUnlockedKind = null;
        unlockSerial += 1;
        _swapsStartedAt = _pace.clock;
        _nextSwapAt = _pace.clock + config.firstSwapDelay;
      }
    }
  }

  /// Spends a life for a wrong landing, unless it is part of the same slip
  /// as the last one. Returns whether a life went.
  bool _registerMistake({required bool bomb}) {
    if (_status != RoundStatus.playing) {
      return false;
    }
    combo = 0;
    cleanStreak = 0;
    lastEventMilestone = false;
    lastEventPerfect = false;
    _feverUntil = -1;
    if (elapsed < _graceUntil) {
      lastEvent = RoundEvent.miss;
      eventSerial += 1;
      return false;
    }
    mistakes += 1;
    _pace.noteMistake();
    if (bomb) {
      livesLostToBombs += 1;
    } else {
      livesLostToMisses += 1;
    }
    _graceUntil = elapsed + config.missGraceSeconds;
    lives -= 1;
    if (lives <= 0) {
      lives = 0;
      _status = RoundStatus.gameOver;
      lastEvent = RoundEvent.gameOver;
    } else {
      lastEvent = bomb ? RoundEvent.bomb : RoundEvent.wrong;
    }
    eventSerial += 1;
    return true;
  }

  int _nextLane() {
    if (lanes <= 1) {
      return 0;
    }
    var lane = _random.nextInt(lanes);
    if (lane == _lastLane && _random.nextDouble() < 0.65) {
      lane = (lane + 1 + _random.nextInt(lanes - 1)) % lanes;
    }
    _lastLane = lane;
    return lane;
  }

  /// One spawn, or a wave on several spokes that one ring position catches.
  void _spawnWave() {
    final int most = wave;
    if (most <= 1 || _random.nextDouble() >= config.waveChance) {
      spawn();
      return;
    }
    final int count = 2 + _random.nextInt(most - 1);
    final List<int> free = List<int>.generate(lanes, (int i) => i)
      ..shuffle(_random);
    final int target = rotation + _random.nextInt(_order.length);
    for (var i = 0; i < count && i < free.length; i++) {
      final int lane = free[i];
      spawn(
        lane: lane,
        kind: ObjectKind.normal,
        color: segmentAt(laneSlot(lane), atRotation: target),
      );
    }
  }

  /// A color for a new ball on [lane] that some ring position catches
  /// together with every ball landing close to it on another spoke.
  ObjectColor _fairColor(int lane, double position, ObjectKind kind) {
    final ObjectColor? forced = _forcedColor;
    if (forced != null) {
      _forcedColor = null;
      return forced;
    }
    final List<ObjectColor>? scripted = _scriptedColors;
    if (scripted != null && _scriptIndex < scripted.length) {
      final ObjectColor color = scripted[_scriptIndex];
      _scriptIndex += 1;
      return color;
    }
    final ObjectColor wanted =
        ObjectColor.values[_random.nextInt(activeColors)];
    if (kind == ObjectKind.wild || lanes <= 1) {
      return wanted;
    }
    final double speed = laneSpeed(lane);
    final double landsIn = speed <= 0 ? 0 : (1 - position) / speed;
    final List<Ball> near = <Ball>[
      for (final Ball ball in _balls)
        if (ball.lane != lane &&
            (timeToLand(ball) - landsIn).abs() < config.conflictWindow)
          ball,
    ];
    if (near.isEmpty) {
      return wanted;
    }
    final int n = _order.length;
    final List<int> shared = <int>[
      for (var r = 0; r < n; r++)
        if (near.every((Ball ball) => catches(ball, atRotation: r))) r,
    ];
    if (shared.isEmpty) {
      return wanted;
    }
    final int slot = laneSlot(lane);
    if (kind == ObjectKind.bomb) {
      // A bomb needs one shared position where it does not meet its color.
      final List<ObjectColor> safe = <ObjectColor>[
        for (final ObjectColor color in colors)
          if (shared.any((int r) => segmentAt(slot, atRotation: r) != color))
            color,
      ];
      return safe.contains(wanted) || safe.isEmpty
          ? wanted
          : safe[_random.nextInt(safe.length)];
    }
    final List<ObjectColor> allowed = <ObjectColor>{
      for (final int r in shared) segmentAt(slot, atRotation: r),
    }.toList();
    return allowed.contains(wanted)
        ? wanted
        : allowed[_random.nextInt(allowed.length)];
  }

  ObjectKind _nextKind() {
    final ObjectKind? forced = _forcedKind;
    if (forced != null) {
      _forcedKind = null;
      return forced;
    }
    if (_difficulty.unlocked.isEmpty || _balls.isEmpty) {
      return ObjectKind.normal;
    }
    final double roll = _random.nextDouble();
    var edge = 0.0;
    for (final ObjectKind kind in ObjectKind.values) {
      if (!_difficulty.unlocked.contains(kind)) {
        continue;
      }
      edge += config.specialChances[kind] ?? 0;
      if (roll < edge) {
        return kind;
      }
    }
    return ObjectKind.normal;
  }

  ObjectColor _otherColor(ObjectColor from) {
    final int count = activeColors;
    final int shift = 1 + _random.nextInt(count - 1);
    return ObjectColor.values[(from.index + shift) % count];
  }

  static int _mod(int value, int n) => n <= 0 ? 0 : ((value % n) + n) % n;
}
