import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// A searchlight: from where it hangs to the spot it lights up.
@immutable
class Beam {
  const Beam(this.from, this.to, {required this.radius, this.power = 1});

  final Offset from;
  final Offset to;

  /// Of the spot, at the far end.
  final double radius;

  /// 0 is off, 1 is as bright as it gets.
  final double power;

  /// Golden in the air, nearly white where it lands.
  static const _air = Color(0xFFFFCF7A), _spot = Color(0xFFFFEBC2);

  /// How much of its light falls on [p]: all of it in the middle of the spot,
  /// none a little outside.
  double on(Offset p) {
    final far = (p - to).distance / radius;
    return power * (1 - Curves.easeInOut.transform(((far - .75) / .75).clamp(0, 1)));
  }

  /// The cone in the dusty air, then the spot it ends in.
  void paint(Canvas canvas) {
    final way = to - from, long = way.distance;
    if (power <= 0 || long < 1) return;
    _cone(canvas, way, long);
    final spot = Rect.fromCircle(center: to, radius: radius * 1.12);
    canvas.drawOval(
      spot,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            _spot.withValues(alpha: .46 * power),
            _spot.withValues(alpha: .30 * power),
            _spot.withValues(alpha: 0),
          ],
          stops: const [0, .78, 1],
        ).createShader(spot),
    );
  }

  /// Where the cone has its rows of points, up to where it lands: the closer
  /// together the faster it grows wider. After that there are two more.
  static const _rows = [0, .03, .08, .15, .25, .38, .54, .76, 1];

  /// And in each row, from one edge to the other: soft there, and bright in
  /// between.
  static const _across = [(-1.0, .02), (-.7, .35), (-.4, .68), (-.1, 1.0), (.1, 1.0), (.4, .68), (.7, .35), (1.0, .02)];

  static final _corners = Uint16List.fromList([
    for (var row = 0; row < _rows.length + 1; row++)
      for (var i = row * _across.length; i < (row + 1) * _across.length - 1; i++) ...[
        i,
        i + 1,
        i + _across.length,
        i + 1,
        i + _across.length,
        i + _across.length + 1,
      ],
  ]);

  /// All of it in one go: it is on the screen in every frame of a show, and as
  /// big as that. It fades out inside of the spot, so its end is no line across.
  void _cone(Canvas canvas, Offset way, double long) {
    final side = Offset(-way.dy, way.dx) / long * radius, lands = (1 - radius / long).clamp(0.0, .98);
    final points = Float32List((_rows.length + 2) * _across.length * 2), colors = Int32List(points.length ~/ 2);
    var i = 0;
    void row(double at, double bright) {
      final middle = from + way * at, wide = side * (.12 + .84 * at);
      for (final (out, light) in _across) {
        points
          ..[i * 2] = middle.dx + wide.dx * out
          ..[i * 2 + 1] = middle.dy + wide.dy * out;
        colors[i++] = _air.withValues(alpha: .36 * bright * light * power).toARGB32();
      }
    }

    for (final down in _rows) {
      row(down * lands, 2.1 - 1.2 * down);
    }
    row((1 + lands) / 2, .45);
    row(1, 0);
    final cone = ui.Vertices.raw(ui.VertexMode.triangles, points, colors: colors, indices: _corners);
    canvas.drawVertices(cone, BlendMode.dst, Paint()..blendMode = BlendMode.plus);
    cone.dispose();
  }
}

/// The dust that something heavy throws up when it lands on [foot], [width]
/// wide. [t] is how far it has settled, 0 to 1.
void paintDust(Canvas canvas, Offset foot, double width, double t) {
  if (t <= 0 || t >= 1) return;
  final r = Random(3), go = Curves.easeOutCubic.transform(t);
  final puff = Paint()
    ..color = AppColors.sand.withValues(alpha: .5 * (1 - t))
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
  for (var i = 0; i < 24; i++) {
    final side = i.isEven ? 1 : -1, far = .35 + r.nextDouble() * .75, big = 9 + r.nextDouble() * 13;
    canvas.drawCircle(foot + Offset(side * width * (.38 + far * .75 * go), -6 - r.nextDouble() * 34 * go), big * (.5 + go), puff);
  }
}

/// Cameras going off all over the place, for as long as [time] runs: every
/// flash is a white star that is gone at once.
class CameraFlashes extends StatelessWidget {
  const CameraFlashes({super.key, required this.time, required this.flashes});

  /// 0 to 1.
  final Animation<double> time;

  /// When each goes off, and where on this widget: 0 to 1, across and down.
  final List<(double, Offset)> flashes;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _FlashPainter(time, flashes), size: Size.infinite),
  );
}

class _FlashPainter extends CustomPainter {
  _FlashPainter(this.time, this.flashes) : super(repaint: time);
  final Animation<double> time;
  final List<(double, Offset)> flashes;

  /// How long one stays, as a part of the whole time.
  static const _stay = .09;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (at, where) in flashes) {
      final t = (time.value - at) / _stay;
      if (t <= 0 || t >= 1) continue;
      final bright = t < .2 ? t / .2 : pow(1 - (t - .2) / .8, 2).toDouble();
      final c = where.scale(size.width, size.height), r = 26 + 60 * bright;
      final glow = Rect.fromCircle(center: c, radius: r);
      canvas.drawOval(
        glow,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: bright),
              Colors.white.withValues(alpha: .28 * bright),
              Colors.white.withValues(alpha: 0),
            ],
            stops: const [0, .3, 1],
          ).createShader(glow),
      );
      // The star: four thin rays.
      final ray = Paint()
        ..blendMode = BlendMode.plus
        ..color = Colors.white.withValues(alpha: .85 * bright);
      for (var i = 0; i < 4; i++) {
        final a = i * pi / 2 + .35, tip = c + Offset(cos(a), sin(a)) * r * 1.5, side = Offset(-sin(a), cos(a)) * 2.4;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + side.dx, c.dy + side.dy)
            ..lineTo(tip.dx, tip.dy)
            ..lineTo(c.dx - side.dx, c.dy - side.dy)
            ..close(),
          ray,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FlashPainter old) => old.flashes != flashes;
}
