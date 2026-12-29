import 'package:flutter/material.dart';

import 'slab.dart';

/// A bar that is [full] to its share, 0 to 1: a groove with light in it. It
/// fills from where the reading starts.
class FillBar extends StatelessWidget {
  const FillBar(this.full, {super.key, required this.color, this.high = 13});
  final double full, high;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, high),
    painter: _FillPainter(full, color, toLeft: Directionality.of(context) == TextDirection.rtl),
  );
}

class _FillPainter extends CustomPainter {
  const _FillPainter(this.full, this.color, {required this.toLeft});
  final double full;
  final Color color;
  final bool toLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final groove = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)), inside = groove.deflate(2);
    canvas
      ..drawRRect(groove, Paint()..color = Slab.ink)
      ..drawRRect(inside, Paint()..color = const Color(0xFF120728));
    if (full <= 0) return;
    // Never shorter than it is high, so that both of its ends stay round.
    final wide = inside.height + (inside.width - inside.height) * full.clamp(0, 1);
    final light = RRect.fromLTRBR(
      toLeft ? inside.right - wide : inside.left,
      inside.top,
      toLeft ? inside.right : inside.left + wide,
      inside.bottom,
      Radius.circular(inside.height / 2),
    );
    canvas
      ..drawRRect(
        light,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, .35)!, color, SlabLook.deep(color, .75)],
          ).createShader(light.outerRect),
      )
      ..drawRRect(
        RRect.fromLTRBR(light.left + 4, light.top + 1.2, light.right - 4, light.top + 1.2 + inside.height * .25, const Radius.circular(3)),
        Paint()..color = Colors.white.withValues(alpha: .5),
      );
  }

  @override
  bool shouldRepaint(_FillPainter old) => old.full != full || old.color != color || old.toLeft != toLeft;
}
