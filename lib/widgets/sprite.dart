import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Something small that is on the screen many times, and moves in every frame:
/// one picture of it is made, and all of them are drawn with that in one go.
class Sprite {
  Sprite({required this.side, required this.draw, this.sharp = 2, this.blend = BlendMode.srcOver});

  /// How big the square is that it is in the middle of, and how many pixels of
  /// its picture there are to one unit.
  final double side, sharp;

  /// Draws it around the origin.
  final void Function(Canvas canvas) draw;

  /// With what is under it.
  final BlendMode blend;

  late final ui.Image _image = _make();
  late final _paint = Paint()
    ..filterQuality = FilterQuality.low
    ..blendMode = blend;

  ui.Image _make() {
    final recorder = ui.PictureRecorder(), pixels = (side * sharp).round();
    draw(
      Canvas(recorder)
        ..scale(sharp)
        ..translate(side / 2, side / 2),
    );
    final picture = recorder.endRecording(), image = picture.toImageSync(pixels, pixels);
    picture.dispose();
    return image;
  }

  /// Draws [count] of them: number i in the middle of `at(i)`, so many times
  /// its size, and with so much of its light.
  void paint(Canvas canvas, int count, (Offset at, double size, double light) Function(int i) at) {
    final places = Float32List(count * 4), pieces = Float32List(count * 4), colors = Int32List(count);
    for (var i = 0; i < count; i++) {
      final (place, size, light) = at(i);
      places
        ..[i * 4] = size / sharp
        ..[i * 4 + 2] = place.dx - size * side / 2
        ..[i * 4 + 3] = place.dy - size * side / 2;
      pieces
        ..[i * 4 + 2] = _image.width.toDouble()
        ..[i * 4 + 3] = _image.height.toDouble();
      colors[i] = (light.clamp(0.0, 1.0) * 255).round() << 24 | 0xFFFFFF;
    }
    canvas.drawRawAtlas(_image, places, pieces, colors, BlendMode.modulate, null, _paint);
  }
}
