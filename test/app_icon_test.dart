import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gyra/game/playfield_palette.dart';
import 'package:gyra/rules/object_color.dart';

/// Writes assets/branding/app_icon.png. Off unless APP_ICON=1:
///
/// APP_ICON=1 flutter test test/app_icon_test.dart
/// dart run flutter_launcher_icons
void main() {
  test('app icon', () async {
    if (Platform.environment['APP_ICON'] != '1') {
      return;
    }
    const double size = 1024;
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    const Offset c = Offset(size / 2, size * 0.56);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, size, size),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, size),
          <Color>[const Color(0xFF1B2452), const Color(0xFF06142C)],
        ),
    );
    canvas.drawCircle(
      c,
      size * 0.46,
      Paint()
        ..shader = ui.Gradient.radial(c, size * 0.46, <Color>[
          const Color(0x553D4A8A),
          const Color(0x003D4A8A),
        ]),
    );
    const double radius = size * 0.27;
    const double band = size * 0.12;
    const double seg = 2 * math.pi / 5;
    const double gap = 0.07;
    final Rect circle = Rect.fromCircle(center: c, radius: radius);
    for (var i = 0; i < 5; i++) {
      final ObjectColor color = ObjectColor.values[i];
      final double mid = -math.pi / 2 + i * seg;
      canvas.drawArc(
        circle.shift(const Offset(0, 14)),
        mid - seg / 2 + gap,
        seg - gap * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band
          ..color = const Color(0x55000000),
      );
      canvas.drawArc(
        circle,
        mid - seg / 2 + gap,
        seg - gap * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band
          ..color = PlayfieldPalette.fill(color),
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius + band * 0.3),
        mid - seg / 2 + gap + 0.04,
        seg - gap * 2 - 0.08,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band * 0.14
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x55FFFFFF),
      );
    }
    // The red ball dropping onto the red segment at the top.
    const Offset ball = Offset(size / 2, size * 0.145);
    const double r = size * 0.085;
    canvas.drawCircle(
      ball + const Offset(0, 12),
      r,
      Paint()..color = const Color(0x55000000),
    );
    canvas.drawCircle(
      ball,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          ball + const Offset(-r * 0.35, -r * 0.4),
          r * 1.4,
          <Color>[
            const Color(0xFFFFB3BB),
            PlayfieldPalette.fill(ObjectColor.red),
            PlayfieldPalette.shade(ObjectColor.red),
          ],
          const <double>[0, 0.45, 1],
        ),
    );
    // Motion lines above the ball.
    final Paint trail = Paint()
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x66FFF8EC);
    canvas.drawLine(
      ball + const Offset(-36, -r - 14),
      ball + const Offset(-36, -r - 44),
      trail,
    );
    canvas.drawLine(
      ball + const Offset(36, -r - 14),
      ball + const Offset(36, -r - 44),
      trail,
    );
    // Center dot of the hub.
    canvas.drawCircle(c, size * 0.07, Paint()..color = const Color(0xFF2A3570));
    final ui.Image image = await recorder.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('assets/branding/app_icon.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());

    // Android adaptive icons crop to a circle or squircle: the foreground
    // is the same art at 60 %, centered, on transparent.
    final ui.PictureRecorder padded = ui.PictureRecorder();
    final Canvas fg = Canvas(padded);
    const double scale = 0.6;
    fg.translate(size * (1 - scale) / 2, size * (1 - scale) / 2);
    fg.scale(scale);
    fg.clipRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, size, size),
        const Radius.circular(size * 0.22),
      ),
    );
    fg.drawImage(image, Offset.zero, Paint());
    final ui.Image fgImage = await padded.endRecording().toImage(
      size.toInt(),
      size.toInt(),
    );
    final fgBytes = await fgImage.toByteData(format: ui.ImageByteFormat.png);
    File('assets/branding/app_icon_foreground.png')
        .writeAsBytesSync(fgBytes!.buffer.asUint8List());
  });
}
