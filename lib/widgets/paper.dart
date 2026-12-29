import 'package:flutter/material.dart';

import 'slab.dart';
import 'still_paint.dart';

/// Thick paper with an ink line around it.
class PaperPainter extends StillPainter {
  const PaperPainter({this.radius = 10, this.color, this.pin});
  final double radius;

  /// Another paper than the cream one of a photo.
  final Color? color;

  /// The color of the pin that holds it, in the middle of its upper edge.
  final Color? pin;

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)), face = all.deflate(2), paper = color ?? const Color(0xFFFFF8E8);
    canvas
      ..drawRRect(all.shift(const Offset(0, 4)), Paint()..color = const Color(0x4D1E0A02))
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(paper, Colors.white, .7)!, paper, Color.lerp(paper, const Color(0xFFE2B878), .35)!],
            stops: const [0, .6, 1],
          ).createShader(face.outerRect),
      );
    if (pin case final pin?) Pin.paint(canvas, Offset(size.width / 2, 2), pin);
  }

  @override
  Object get traits => (radius, color, pin);

  @override
  double over(Size size) => 10;
}

/// A round pin in a board, seen from above.
abstract final class Pin {
  static const colors = [Color(0xFFE8384A), Color(0xFFFFBE2E), Color(0xFF1FB6C9)];

  static void paint(Canvas canvas, Offset at, Color color) => canvas
    ..drawOval(Rect.fromCenter(center: at + const Offset(3, 7), width: 16, height: 11), Paint()..color = const Color(0x52000000))
    ..drawCircle(at, 9, Paint()..color = Slab.ink)
    ..drawCircle(at, 7.2, Paint()..color = SlabLook.deep(color, .7))
    ..drawCircle(at + const Offset(-.6, -1), 6, Paint()..color = color)
    ..drawCircle(at + const Offset(-2.2, -2.8), 2.1, Paint()..color = Colors.white.withValues(alpha: .85));
}

/// A square photo with a white edge of thick paper.
class PaperPhoto extends StatelessWidget {
  const PaperPhoto({super.key, this.size = 64, this.dim = false, required this.child});
  final double size;

  /// It is not about them any more.
  final bool dim;

  /// The picture. It gets all of the room in the edge.
  final Widget child;

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: PaperPainter(radius: size * .14, color: dim ? const Color(0xFFB9ADD0) : null),
    child: Padding(
      padding: EdgeInsets.all(size * .075),
      child: Container(
        width: size * .85,
        height: size * .85,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * .09)),
        foregroundDecoration: BoxDecoration(
          color: dim ? const Color(0x7A2A164F) : null,
          borderRadius: BorderRadius.circular(size * .09),
          border: Border.all(color: Slab.ink, width: 1.6),
        ),
        child: child,
      ),
    ),
  );
}
