import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'slab.dart';

/// A thick golden frame with a picture or a board in it.
class GoldFrame extends StatelessWidget {
  const GoldFrame({super.key, this.wide = 7, this.radius = 20, required this.child});

  /// How wide the gold is, with the ink lines on both sides of it.
  final double wide, radius;
  final Widget child;

  static const depth = 5.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: GoldFramePainter(wide: wide, radius: radius, depth: depth),
    child: Padding(
      padding: EdgeInsets.fromLTRB(wide, wide, wide, wide + depth),
      child: ClipRRect(borderRadius: BorderRadius.circular(radius - wide), child: child),
    ),
  );
}

/// Paints a [GoldFrame] over all of its box, with a dark groove where what is
/// in it begins.
class GoldFramePainter extends CustomPainter {
  const GoldFramePainter({this.wide = 7, this.radius = 20, this.depth = GoldFrame.depth, this.top = 0});
  final double wide, radius, depth;

  /// How far down it begins.
  final double top;

  static const _line = Slab.line;

  /// The place in the frame, on a box of [size].
  RRect inside(Size size) => RRect.fromLTRBR(wide, top + wide, size.width - wide, size.height - depth - wide, Radius.circular(radius - wide));

  @override
  void paint(Canvas canvas, Size size) {
    final all = RRect.fromLTRBR(0, top, size.width, size.height, Radius.circular(radius)), corner = Radius.circular(radius - _line);
    final face = RRect.fromLTRBR(_line, top + _line, size.width - _line, size.height - depth - _line, corner);
    canvas
      ..drawRRect(all.shift(const Offset(0, 5)), Paint()..color = const Color(0x47000000))
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(RRect.fromLTRBR(_line, top + _line + depth, size.width - _line, size.height - _line, corner), Paint()..color = const Color(0xFF9A5208))
      ..drawRRect(
        face,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF0B8), AppColors.gold, Color(0xFFE48D14), Color(0xFFFFD65C), Color(0xFFE48D14)],
            stops: [0, .22, .52, .78, 1],
          ).createShader(face.outerRect),
      )
      ..drawRRect(
        face.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: .6),
      )
      ..drawRRect(inside(size).inflate(1.6), Paint()..color = const Color(0xFF3A1206));
  }

  @override
  bool shouldRepaint(GoldFramePainter old) => old.wide != wide || old.radius != radius || old.depth != depth || old.top != top;
}
