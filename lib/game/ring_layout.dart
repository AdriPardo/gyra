import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Where the ring and its spokes sit inside a viewport.
///
/// The ring is centered. Each spoke points at one slot of the ring (slots
/// are counted clockwise from the top) and runs outward from the ring's
/// outer edge. Every spoke has the same length, so balls on any spoke take
/// the same pixels to fall, and the longest that fits on every one is used.
class RingLayout {
  RingLayout._({
    required this.width,
    required this.height,
    required this.center,
    required this.radius,
    required this.thickness,
    required this.spokeLength,
    required this.ballSize,
    required this.segments,
    required this.slots,
    required this.centerShare,
  });

  /// Height of the ring's center, as a share of the viewport, for these
  /// spokes. With only the top spoke the ring sits low, so the fall is long
  /// and readable. With a spoke below it, the ring moves to the middle.
  static double centerShareFor(List<int> slots) =>
      slots.every((int slot) => slot == 0) ? 0.64 : 0.5;

  factory RingLayout(
    double rawWidth,
    double rawHeight, {
    int segments = 3,
    List<int> slots = const <int>[0],
    double? centerShare,
  }) {
    final double width = rawWidth.isFinite && rawWidth > 0 ? rawWidth : 1;
    final double height = rawHeight.isFinite && rawHeight > 0 ? rawHeight : 1;
    final int n = segments < 2 ? 2 : segments;
    final double shortest = math.min(width, height);
    var radius = (shortest * 0.24).clamp(46.0, 150.0);
    if (radius * 2 > shortest * 0.7) {
      radius = shortest * 0.35;
    }
    final double thickness = radius * 0.36;
    var ballSize = (radius * 0.42).clamp(22.0, 62.0);
    final double share = centerShare ?? centerShareFor(slots);
    final Offset center = Offset(width / 2, height * share);
    const double margin = 10;
    final double outer = radius + thickness / 2;
    var spokeLength = double.infinity;
    for (final int slot in slots) {
      final double angle = slot * 2 * math.pi / n;
      final double dx = math.sin(angle);
      final double dy = -math.cos(angle);
      // Distance from the center to the viewport edge along this direction.
      var reach = double.infinity;
      if (dx > 1e-6) {
        reach = math.min(reach, (width - margin - center.dx) / dx);
      } else if (dx < -1e-6) {
        reach = math.min(reach, (center.dx - margin) / -dx);
      }
      if (dy > 1e-6) {
        reach = math.min(reach, (height - margin - center.dy) / dy);
      } else if (dy < -1e-6) {
        reach = math.min(reach, (center.dy - margin) / -dy);
      }
      spokeLength = math.min(spokeLength, reach - outer - ballSize / 2);
    }
    if (!spokeLength.isFinite || spokeLength < ballSize) {
      spokeLength = math.max(ballSize, shortest * 0.2);
    }
    if (ballSize > spokeLength / 2) {
      ballSize = math.max(12, spokeLength / 2);
    }
    return RingLayout._(
      width: width,
      height: height,
      center: center,
      radius: radius,
      thickness: thickness,
      spokeLength: spokeLength,
      ballSize: ballSize,
      segments: n,
      slots: List<int>.unmodifiable(slots),
      centerShare: share,
    );
  }

  final double width;
  final double height;
  final Offset center;

  /// Radius of the middle of the ring band.
  final double radius;

  /// Width of the ring band.
  final double thickness;

  /// Pixels a ball falls, from where it appears to where it lands.
  final double spokeLength;
  final double ballSize;
  final int segments;

  /// Slot each spoke points at, by spoke index.
  final List<int> slots;

  /// Height of the center as a share of [height].
  final double centerShare;

  double get outerRadius => radius + thickness / 2;

  double get innerRadius => radius - thickness / 2;

  /// Angle of one segment, in radians.
  double get segmentAngle => 2 * math.pi / segments;

  /// Clockwise angle from the top of [slot], in radians.
  double slotAngle(int slot) => slot * segmentAngle;

  /// Clockwise angle from the top of spoke [lane].
  double laneAngle(int lane) {
    final int index = lane < 0 || lane >= slots.length ? 0 : lane;
    return slotAngle(slots[index]);
  }

  /// Point at [distance] from the center along a clockwise-from-top
  /// [angle].
  Offset polar(double angle, double distance) {
    return Offset(
      center.dx + math.sin(angle) * distance,
      center.dy - math.cos(angle) * distance,
    );
  }

  /// Center of a ball on spoke [lane] at fall [position] (0 to 1).
  Offset ballCenter(int lane, double position) {
    final double t = position.clamp(0.0, 1.0);
    final double distance = outerRadius + ballSize / 2 + spokeLength * (1 - t);
    return polar(laneAngle(lane), distance);
  }

  /// Where a ball on spoke [lane] touches the ring.
  Offset landingPoint(int lane) => polar(laneAngle(lane), outerRadius);
}
