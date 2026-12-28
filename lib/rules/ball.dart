import 'package:gyra/rules/object_color.dart';

/// One colored ball falling down a spoke toward the ring.
///
/// [position] runs from 0 (the outer edge, where it appears) to 1 (the ring,
/// where it lands) and is advanced by the round. [lane] is the spoke it rides.
/// Callers must not replace balls in the round's list.
class Ball {
  Ball({
    required this.id,
    required this.color,
    required this.position,
    this.kind = ObjectKind.normal,
    this.lane = 0,
    this.alternateColor,
  });

  final int id;
  ObjectColor color;
  final ObjectKind kind;
  final int lane;
  double position;

  /// The color a chameleon switches to. Null for every other kind.
  final ObjectColor? alternateColor;

  /// True once a chameleon has switched.
  bool switched = false;

  /// Whether the ring, as it stands, would catch this ball correctly.
  bool aligned = false;

  /// Where the ball was when the ring last turned to catch it. A catch that
  /// was lined up late (see `RoundConfig.perfectFrom`) is a perfect catch.
  double alignedAt = 0;
}
