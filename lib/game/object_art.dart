import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'package:gyra/game/playfield_palette.dart';
import 'package:gyra/game/presentation.dart';
import 'package:gyra/rules/object_color.dart';

/// Shape and symbol drawing shared by falling balls, the shop, and effects.
abstract final class ObjectArt {
  static final Path _path = Path();
  static final Paint _bomb = Paint()..color = const Color(0xFF262A3F);
  static final Paint _bombShine = Paint()..color = const Color(0x55FFFFFF);
  static final Paint _fuse = Paint()
    ..color = const Color(0xFFB98A5A)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  static final Paint _spark = Paint()..color = PlayfieldPalette.gold;
  static final Paint _danger = Paint()
    ..color = PlayfieldPalette.coral
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final Paint _white = Paint()..color = PlayfieldPalette.cream;
  static final Paint _gold = Paint()..color = PlayfieldPalette.gold;
  static final Paint _goldEdge = Paint()
    ..color = const Color(0xFFC98A00)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  static final Paint _dash = Paint()
    ..color = PlayfieldPalette.cream
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;

  static Path shape(Rect rect, ObjectShape shape) {
    final Path p = _path..reset();
    switch (shape) {
      case ObjectShape.circle:
        p.addOval(
          Rect.fromCircle(center: rect.center, radius: rect.shortestSide / 2),
        );
      case ObjectShape.diamond:
        p
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.center.dy)
          ..lineTo(rect.center.dx, rect.bottom)
          ..lineTo(rect.left, rect.center.dy)
          ..close();
      case ObjectShape.hexagon:
        final double r = rect.shortestSide / 2 * 1.08;
        for (var i = 0; i < 6; i++) {
          final double a = math.pi / 6 + i * math.pi / 3;
          final Offset point =
              rect.center + Offset(math.cos(a), math.sin(a)) * r;
          if (i == 0) {
            p.moveTo(point.dx, point.dy);
          } else {
            p.lineTo(point.dx, point.dy);
          }
        }
        p.close();
      case ObjectShape.star:
        _star(p, rect.center, rect.shortestSide / 2 * 1.15, 0.5);
      case ObjectShape.rounded:
        p.addRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(rect.height * 0.3)),
        );
    }
    return p;
  }

  static void _star(Path p, Offset center, double r, double inner) {
    for (var i = 0; i < 10; i++) {
      final double a = -math.pi / 2 + i * math.pi / 5;
      final double radius = i.isEven ? r : r * inner;
      final Offset point = center + Offset(math.cos(a), math.sin(a)) * radius;
      if (i == 0) {
        p.moveTo(point.dx, point.dy);
      } else {
        p.lineTo(point.dx, point.dy);
      }
    }
    p.close();
  }

  /// The symbol that names a color without relying on hue.
  static void symbol(Canvas canvas, Offset c, double s, ObjectColor color) {
    final Paint paint = PlayfieldPaints.label(color);
    final Path p = _path..reset();
    switch (color) {
      case ObjectColor.red:
        canvas.drawCircle(c, s * 0.5, paint);
        return;
      case ObjectColor.blue:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: s * 0.9, height: s * 0.9),
            Radius.circular(s * 0.15),
          ),
          paint,
        );
        return;
      case ObjectColor.yellow:
        p
          ..moveTo(c.dx, c.dy - s * 0.55)
          ..lineTo(c.dx + s * 0.55, c.dy + s * 0.42)
          ..lineTo(c.dx - s * 0.55, c.dy + s * 0.42)
          ..close();
      case ObjectColor.green:
        final double t = s * 0.2;
        canvas.drawRect(
          Rect.fromCenter(center: c, width: s, height: t * 2),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(center: c, width: t * 2, height: s),
          paint,
        );
        return;
      case ObjectColor.purple:
        _star(p, c, s * 0.6, 0.45);
    }
    canvas.drawPath(p, paint);
  }

  /// Draws one object of [color] and [kind] filling [rect].
  static void draw(
    Canvas canvas,
    Rect rect,
    ObjectShape skin,
    ObjectColor color,
    ObjectKind kind, {
    ObjectColor? alternate,
    double clock = 0,
  }) {
    if (kind == ObjectKind.bomb) {
      _drawBomb(canvas, rect, clock, color);
      return;
    }
    final Path body = shape(rect.shift(const Offset(0, 5)), skin);
    canvas.drawPath(body, PlayfieldPaints.shadow);
    if (kind == ObjectKind.wild) {
      final Path wild = shape(rect, skin);
      canvas.save();
      canvas.clipPath(wild);
      final double band = rect.width / ObjectColor.values.length;
      for (var i = 0; i < ObjectColor.values.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(rect.left + band * i, rect.top, band + 1, rect.height),
          PlayfieldPaints.fill(ObjectColor.values[i]),
        );
      }
      canvas.restore();
      _star(_path..reset(), rect.center, rect.shortestSide * 0.3, 0.45);
      canvas.drawPath(_path, _white);
      return;
    }
    canvas.drawPath(shape(rect, skin), PlayfieldPaints.shade(color));
    canvas.drawPath(
      shape(
        Rect.fromLTRB(rect.left, rect.top, rect.right, rect.bottom - 4),
        skin,
      ),
      PlayfieldPaints.fill(color),
    );
    canvas.drawOval(
      Rect.fromLTWH(
        rect.left + rect.width * 0.18,
        rect.top + rect.height * 0.12,
        rect.width * 0.34,
        rect.height * 0.2,
      ),
      PlayfieldPaints.gloss,
    );
    symbol(canvas, rect.center, rect.shortestSide * 0.34, color);
    if (kind == ObjectKind.chameleon) {
      // A spinning dashed ring warns that the color will change.
      final double r = rect.shortestSide / 2 + 6;
      for (var i = 0; i < 8; i++) {
        final double a = clock * 3 + i * math.pi / 4;
        canvas.drawArc(
          Rect.fromCircle(center: rect.center, radius: r),
          a,
          math.pi / 8,
          false,
          _dash,
        );
      }
      if (alternate != null) {
        canvas.drawCircle(
          rect.topRight + const Offset(-4, 4),
          rect.shortestSide * 0.16,
          PlayfieldPaints.fill(alternate),
        );
      }
    }
    if (kind == ObjectKind.coin) {
      final Offset at = rect.topRight + const Offset(-2, 2);
      final double r = rect.shortestSide * 0.2;
      canvas.drawCircle(at, r, _gold);
      canvas.drawCircle(at, r, _goldEdge);
      canvas.drawCircle(at, r * 0.45, _goldEdge);
    }
  }

  /// A bomb wears its color as a pulsing ring and a crossed-out symbol: it
  /// must land on any segment except that one.
  static void _drawBomb(
    Canvas canvas,
    Rect rect,
    double clock,
    ObjectColor color,
  ) {
    final double r = rect.shortestSide / 2;
    final Offset c = rect.center;
    canvas.drawCircle(c + const Offset(0, 5), r, PlayfieldPaints.shadow);
    canvas.drawCircle(c, r, _bomb);
    canvas.drawCircle(c + Offset(-r * 0.35, -r * 0.35), r * 0.22, _bombShine);
    final double pulse = 0.5 + 0.5 * math.sin(clock * 14);
    _danger
      ..color = PlayfieldPalette.fill(color)
          .withValues(alpha: 0.55 + 0.45 * pulse)
      ..strokeWidth = 4;
    canvas.drawCircle(c, r + 4, _danger);
    final Offset top = c + Offset(r * 0.5, -r * 0.8);
    canvas.drawLine(top, top + Offset(r * 0.3, -r * 0.35), _fuse);
    canvas.drawCircle(top + Offset(r * 0.3, -r * 0.35), 3 + 2 * pulse, _spark);
    canvas.drawCircle(c, r * 0.5, PlayfieldPaints.fill(color));
    symbol(canvas, c, r * 0.5, color);
    // A slash: not this color.
    final double x = r * 0.62;
    _fuse
      ..color = PlayfieldPalette.coral
      ..strokeWidth = 4;
    canvas.drawLine(c + Offset(-x, x), c + Offset(x, -x), _fuse);
    _fuse
      ..color = const Color(0xFFB98A5A)
      ..strokeWidth = 3;
  }
}
