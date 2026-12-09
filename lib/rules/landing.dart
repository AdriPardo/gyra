import 'package:gyra/rules/object_color.dart';

/// How a ball met the ring.
enum LandingVerdict {
  /// Caught by the right segment (or wild, or a bomb defused).
  correct,

  /// Landed on a wrong segment, or a bomb landed on its own color.
  wrong,
}

/// One ball reaching the ring. The playfield reads these for effects.
class Landing {
  const Landing({
    required this.verdict,
    required this.color,
    required this.segment,
    required this.kind,
    required this.lane,
    this.pointsAwarded = 0,
    this.multiplier = 1,
    this.milestone = false,
    this.perfect = false,
    this.feverStarted = false,
    this.costLife = false,
  });

  final LandingVerdict verdict;

  /// The ball's color when it landed.
  final ObjectColor color;

  /// The ring segment it landed on.
  final ObjectColor segment;
  final ObjectKind kind;

  /// The spoke it fell down.
  final int lane;
  final int pointsAwarded;
  final int multiplier;

  /// True when this catch landed on a configured combo milestone.
  final bool milestone;

  /// True when the ring was turned into place in the last stretch.
  final bool perfect;
  final bool feverStarted;

  /// True when this landing spent a life.
  final bool costLife;

  bool get correct => verdict == LandingVerdict.correct;

  /// A bomb that landed on another color.
  bool get defused => correct && kind == ObjectKind.bomb;
}
