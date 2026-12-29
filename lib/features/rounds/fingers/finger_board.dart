import 'dart:math';

import 'package:flutter/material.dart';

import '../../../widgets/medal.dart';
import '../../../widgets/slab.dart';
import '../../../widgets/still_paint.dart';

/// The board everyone puts a finger on: a thick frame, and set into it a glass
/// with light under it.
class FingerBoard extends StatelessWidget {
  const FingerBoard({super.key, required this.look, this.rim});
  final SlabLook look;

  /// The line of light around the frame, when it is not white.
  final Color? rim;

  static const _corner = 32.0, _frame = 8.0, _glass = _corner - _frame - Slab.line;

  @override
  Widget build(BuildContext context) => Slab(
    look: look,
    radius: _corner,
    depth: 8,
    rim: rim,
    wide: rim == null ? 1.8 : 3.5,
    gloss: false,
    padding: const EdgeInsets.all(_frame),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_glass),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(look.face, look.side, .62)!, Color.lerp(look.face, look.side, .2)!],
        ),
        border: Border.all(color: Slab.ink, width: Slab.line),
      ),
      child: const StillPaint(painter: _GlassPainter(_glass), child: SizedBox.expand()),
    ),
  );
}

/// What is on the glass, around the middle of it: the light, the grooves, and
/// a star of two squares.
class _GlassPainter extends StillPainter {
  const _GlassPainter(this.corner);
  final double corner;

  @override
  void paint(Canvas canvas, Size size) {
    const line = Slab.line;
    final box = (Offset.zero & size).deflate(line), mid = box.center, far = size.longestSide * .62;
    final around = Rect.fromCircle(center: mid, radius: far);
    Color light(double a) => Colors.white.withValues(alpha: a);
    Paint pen(double wide, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(box, Radius.circular(corner - line)))
      ..drawRect(box, Paint()..shader = RadialGradient(colors: [light(.30), light(.09), light(0)], stops: const [0, .5, 1]).createShader(around));

    final rays = Path();
    for (var i = 0; i < 16; i++) {
      final a = (i + .5) * pi / 8;
      rays.moveTo(mid.dx, mid.dy);
      for (final side in const [-.1, .1]) {
        rays.lineTo(mid.dx + cos(a + side) * far * 1.3, mid.dy + sin(a + side) * far * 1.3);
      }
      rays.close();
    }
    canvas.drawPath(rays, Paint()..shader = RadialGradient(colors: [light(.11), light(.02)]).createShader(around));

    for (var r = 62.0; r < far * 1.3; r += 44) {
      canvas
        ..drawCircle(mid, r + 2, pen(2, Colors.black.withValues(alpha: .20)))
        ..drawCircle(mid, r, pen(2, light(.13)));
    }

    final star = Path(), big = size.shortestSide * .42;
    for (final turn in const [0.0, pi / 4]) {
      star.addPolygon([for (var i = 0; i < 4; i++) mid + Offset.fromDirection(turn + i * pi / 2, big)], true);
    }
    canvas
      ..drawPath(star.shift(const Offset(0, 2.5)), pen(3, Colors.black.withValues(alpha: .22)))
      ..drawPath(star, pen(3, light(.17)));
    final knots = Paint()..color = light(.34);
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(mid + Offset.fromDirection(i * pi / 4, big), 4.5, knots);
    }

    // The frame throws its shadow on it.
    final shade = Rect.fromLTWH(0, 0, size.width, 20);
    canvas
      ..drawRect(
        shade,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x73000000), Color(0x00000000)],
          ).createShader(shade),
      )
      ..restore();
  }

  @override
  Object get traits => corner;
}

/// The place of a finger on the board: a ring that sticks out around it, and
/// the light that it throws.
class FingerSpot extends StatelessWidget {
  const FingerSpot({super.key, required this.color, required this.child, this.power = 1});

  /// Of the light.
  final Color color;

  /// How bright it is.
  final double power;

  /// A [Medal] of [size].
  final Widget child;

  static const size = 104.0, light = 230.0;

  /// The glass inside a ring of this [color]: it is night down there.
  static SlabLook under(Color color) {
    Color down(double by) => Color.lerp(color, const Color(0xFF1D0B45), by)!;
    return SlabLook(light: down(.46), face: down(.68), side: down(.86));
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: light,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: .75 * power),
            color.withValues(alpha: .30 * power),
            color.withValues(alpha: 0),
          ],
          stops: const [.44, .62, 1],
        ),
      ),
      child: Center(child: child),
    ),
  );
}

/// Waves that run out from the fingers [at] these places.
class FingerWaves extends CustomPainter {
  FingerWaves(this.at, this.time) : super(repaint: time);
  final List<(Offset, Color)> at;
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (at, color) in at) {
      for (final late in const [0.0, .5]) {
        final t = (time.value + late) % 1;
        canvas.drawCircle(
          at,
          FingerSpot.size / 2 + 54 * Curves.easeOut.transform(t),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - t) + 1
            ..color = color.withValues(alpha: .8 * (1 - t)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(FingerWaves old) => true;
}
