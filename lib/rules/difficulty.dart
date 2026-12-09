import 'package:gyra/rules/object_color.dart';

/// One moment in a round when the schedule changes one thing.
///
/// A step may change fall speed, the spawn interval, how many ring segments
/// are active, how many spokes drop balls, or unlock a special ball. [atSeconds] is
/// elapsed playing time; paused time does not count. Omit a value to leave
/// that family alone. A step that sets both speed and interval is legal only
/// when the config says so. The default schedule never does that.
class DifficultyStep {
  const DifficultyStep({
    required this.atSeconds,
    this.fallSpeed,
    this.spawnInterval,
    this.colors,
    this.lanes,
    this.wave,
    this.unlock,
    this.swaps = false,
  }) : assert(atSeconds >= 0, 'atSeconds must be >= 0'),
       assert(
         fallSpeed != null ||
             spawnInterval != null ||
             colors != null ||
             lanes != null ||
             wave != null ||
             unlock != null ||
             swaps,
         'a step must change a value',
       ),
       assert(fallSpeed == null || fallSpeed > 0, 'fallSpeed must be positive'),
       assert(
         spawnInterval == null || spawnInterval > 0,
         'spawnInterval must be positive',
       ),
       assert(colors == null || colors >= 2, 'colors must be >= 2'),
       assert(lanes == null || lanes >= 1, 'lanes must be >= 1'),
       assert(wave == null || wave >= 1, 'wave must be >= 1');

  final double atSeconds;
  final double? fallSpeed;
  final double? spawnInterval;

  /// How many of [ObjectColor.values] are ring segments, in declaration order.
  final int? colors;

  /// How many spokes drop balls toward the ring.
  final int? lanes;

  /// Most balls that may appear together, one per spoke.
  final int? wave;

  /// A special ball that may appear from this step on.
  final ObjectKind? unlock;

  /// From this step on, two ring segments trade places every so often (see
  /// `RoundConfig.swapGap`). Each swap is announced first.
  final bool swaps;

  /// True when the step adds something the player has to learn or juggle:
  /// a segment, a spoke, a wave size, a special ball, or swaps. The round
  /// brings these in one at a time.
  bool get isNovelty =>
      colors != null ||
      lanes != null ||
      wave != null ||
      unlock != null ||
      swaps;

  bool get changesSpeed => fallSpeed != null;

  bool get changesInterval => spawnInterval != null;

  bool get changesBoth => changesSpeed && changesInterval;
}

/// Plays the schedule forward. The round owns one of these.
class DifficultyCursor {
  DifficultyCursor({
    required this.fallSpeed,
    required this.spawnInterval,
    required this.steps,
    this.colors = 3,
    this.lanes = 1,
  }) : _openingColors = colors,
       _openingLanes = lanes;

  final List<DifficultyStep> steps;
  final int _openingColors;
  final int _openingLanes;
  double fallSpeed;
  double spawnInterval;
  int colors;
  int lanes;
  int wave = 1;
  bool swaps = false;
  final Set<ObjectKind> unlocked = <ObjectKind>{};
  int applied = 0;

  /// Steps applied by the latest [catchUp], in order. Cleared on each call.
  final List<DifficultyStep> fresh = <DifficultyStep>[];

  /// Applies every step whose time is at or before [elapsedSeconds], but at
  /// most [maxNovelties] novelty steps (see [DifficultyStep.isNovelty]). The
  /// rest wait, in order, for a later call.
  void catchUp(double elapsedSeconds, {int maxNovelties = 1 << 30}) {
    fresh.clear();
    var novelties = 0;
    while (applied < steps.length &&
        elapsedSeconds >= steps[applied].atSeconds) {
      final DifficultyStep step = steps[applied];
      if (step.isNovelty) {
        if (novelties >= maxNovelties) {
          break;
        }
        novelties += 1;
      }
      final double? speed = step.fallSpeed;
      final double? interval = step.spawnInterval;
      if (speed != null) {
        fallSpeed = speed;
      }
      if (interval != null) {
        spawnInterval = interval;
      }
      final int? nextColors = step.colors;
      if (nextColors != null) {
        colors = nextColors.clamp(2, ObjectColor.values.length);
      }
      final int? nextLanes = step.lanes;
      if (nextLanes != null) {
        lanes = nextLanes.clamp(1, maxLanes);
      }
      final int? nextWave = step.wave;
      if (nextWave != null) {
        wave = nextWave.clamp(1, maxLanes);
      }
      final ObjectKind? kind = step.unlock;
      if (kind != null) {
        unlocked.add(kind);
      }
      if (step.swaps) {
        swaps = true;
      }
      fresh.add(step);
      applied += 1;
    }
  }

  void reset({required double fallSpeed, required double spawnInterval}) {
    this.fallSpeed = fallSpeed;
    this.spawnInterval = spawnInterval;
    colors = _openingColors;
    lanes = _openingLanes;
    wave = 1;
    swaps = false;
    unlocked.clear();
    fresh.clear();
    applied = 0;
  }
}

/// Most spokes a round can run.
const int maxLanes = 3;

/// The endless ramp. Speed and spawn gap are not here: they rise on their
/// own, without a ceiling, as the difficulty clock runs (see
/// `RoundConfig.speedGrowth`). These steps add one new thing every 14 to 30
/// seconds so the round keeps changing:
///
/// - 16 s a fourth segment (green). 30 s wild balls.
/// - 46 s a fifth segment (purple). 62 s a second spoke, from below.
/// - 80 s bombs. 98 s coins. 116 s chameleons.
/// - 134 s balls arriving two at a time. 156 s segments start swapping.
/// - 182 s a third spoke. 212 s waves of three.
///
/// The round never brings two of these in together: each waits until the
/// previous one has had `RoundConfig.noveltyGap` seconds of play. Every
/// segment arrives before the second spoke, so spokes never move once there
/// is more than one.
const List<DifficultyStep> defaultDifficultySteps = <DifficultyStep>[
  DifficultyStep(atSeconds: 16, colors: 4),
  DifficultyStep(atSeconds: 30, unlock: ObjectKind.wild),
  DifficultyStep(atSeconds: 46, colors: 5),
  DifficultyStep(atSeconds: 62, lanes: 2),
  DifficultyStep(atSeconds: 80, unlock: ObjectKind.bomb),
  DifficultyStep(atSeconds: 98, unlock: ObjectKind.coin),
  DifficultyStep(atSeconds: 116, unlock: ObjectKind.chameleon),
  DifficultyStep(atSeconds: 134, wave: 2),
  DifficultyStep(atSeconds: 156, swaps: true),
  DifficultyStep(atSeconds: 182, lanes: 3),
  DifficultyStep(atSeconds: 212, wave: 3),
];
