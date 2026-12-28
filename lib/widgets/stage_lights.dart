import 'dart:math';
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
    final side = Offset(-way.dy, way.dx) / long;
    // Cones inside each other: soft at the edges, bright in the middle. They
    // fade out inside of the spot, so their end is no line across it.
    const cones = 13, bright = .36 / cones;
    final lands = (1 - radius / long).clamp(0.0, .98);
    for (var i = 0; i < cones; i++) {
      final wide = 1 - .9 * i / (cones - 1);
      final near = side * radius * .12 * wide, far = side * radius * .96 * wide;
      canvas.drawPath(
        Path()
          ..moveTo(from.dx + near.dx, from.dy + near.dy)
          ..lineTo(to.dx + far.dx, to.dy + far.dy)
          ..lineTo(to.dx - far.dx, to.dy - far.dy)
          ..lineTo(from.dx - near.dx, from.dy - near.dy)
          ..close(),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            from,
            to,
            [_air.withValues(alpha: bright * 2.1 * power), _air.withValues(alpha: bright * .9 * power), _air.withValues(alpha: 0)],
            [0, lands, 1],
          ),
      );
    }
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
