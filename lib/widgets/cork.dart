import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Cork, as on a board to pin things to. All of it is one small piece again
/// and again, so that it costs as much to draw as a plain color.
abstract final class Cork {
  /// How wide the piece is, and how many pixels of it go to one unit.
  static const _side = 96, _sharp = 2.5, _light = Color(0xFFD49A5E);
  static final ui.Image _piece = _make();

  static ui.Image _make() {
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(_sharp), rnd = Random(7);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _side * 1.0, _side * 1.0), Paint()..color = _light);
    for (final (color, count, most) in const [
      (Color(0x24FFE2B0), 70, 4.5),
      (Color(0x2E8A4C1E), 130, 3.2),
      (Color(0x6E6E3A16), 85, 1.5),
      (Color(0x59FFEBC4), 70, 1.2),
    ]) {
      final paint = Paint()..color = color;
      for (var i = 0; i < count; i++) {
        final x = rnd.nextDouble() * _side, y = rnd.nextDouble() * _side, r = most * (.45 + .55 * rnd.nextDouble()), flat = .55 + .45 * rnd.nextDouble();
        // What sticks out at one edge goes on at the other.
        for (final dx in [-_side, 0, _side]) {
          for (final dy in [-_side, 0, _side]) {
            canvas.drawOval(Rect.fromCenter(center: Offset(x + dx, y + dy), width: 2 * r, height: 2 * r * flat), paint);
          }
        }
      }
    }
    final picture = recorder.endRecording(), image = picture.toImageSync((_side * _sharp).round(), (_side * _sharp).round());
    picture.dispose();
    return image;
  }

  /// Covers [box] with it.
  static void paint(Canvas canvas, Rect box) {
    final small = Matrix4.diagonal3Values(1 / _sharp, 1 / _sharp, 1);
    canvas
      ..drawRect(box, Paint()..shader = ImageShader(_piece, TileMode.repeated, TileMode.repeated, small.storage, filterQuality: FilterQuality.medium))
      // The light comes from above.
      ..drawRect(
        box,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x1FFFE9C0), Color(0x00FFE9C0), Color(0x5C4A1D0C)],
            stops: [0, .35, 1],
          ).createShader(box),
      );
  }
}
