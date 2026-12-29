import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'slab.dart';
import 'still_paint.dart';

/// Someone in the majlis, on a card in their [color]. Their portrait leans out
/// over it.
class SeatCard extends StatelessWidget {
  const SeatCard({super.key, required this.name, required this.color, required this.portrait});
  final String name;
  final Color color;

  /// [face] across.
  final Widget portrait;

  /// How big the portrait is, and how high the card with it.
  static const face = 62.0, high = 68.0;

  @override
  Widget build(BuildContext context) {
    final look = SlabLook.of(color);
    return Stack(
      children: [
        PositionedDirectional(
          start: 14,
          end: 3,
          top: 8,
          bottom: 0,
          child: Slab(
            look: look,
            radius: 20,
            padding: const EdgeInsetsDirectional.only(start: face - 8, end: 10),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, style: AppText.big.copyWith(fontSize: 23, height: 1.35, color: look.text)),
              ),
            ),
          ),
        ),
        PositionedDirectional(start: 0, top: 2, child: portrait),
      ],
    );
  }
}

/// The place of someone who is not here yet.
class FreeSeat extends StatelessWidget {
  const FreeSeat({super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: const Padding(
      padding: EdgeInsetsDirectional.fromSTEB(14, 8, 3, 3),
      child: StillPaint(
        painter: _SeatPainter(),
        child: Center(child: Icon(Icons.person_rounded, size: 32, color: Color(0x66FFF6E5))),
      ),
    ),
  );
}

/// A dashed line around it.
class _SeatPainter extends StillPainter {
  const _SeatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius((Offset.zero & size).deflate(1), const Radius.circular(20));
    final around = (Path()..addRRect(box)).computeMetrics().first, dashes = Path();
    final step = around.length / (around.length / 15).round();
    for (var at = 0.0; at < around.length - 1; at += step) {
      dashes.addPath(around.extractPath(at, at + step * .56), Offset.zero);
    }
    canvas
      ..drawRRect(box, Paint()..color = const Color(0x4D160C30))
      ..drawPath(
        dashes,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.2
          ..color = const Color(0x80FFF6E5),
      );
  }

  @override
  Object get traits => ();
}
