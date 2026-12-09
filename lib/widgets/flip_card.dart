import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';

/// A card that flips in 3D from its back to its front when tapped.
class FlipCard extends StatefulWidget {
  const FlipCard({super.key, required this.front, required this.onFlipped, this.height = 300});

  final Widget front;
  final VoidCallback onFlipped;
  final double height;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  late final _turn = CurvedAnimation(parent: _c, curve: Curves.easeInOutBack);
  bool _started = false;

  void _flip() {
    if (_started) return;
    _started = true;
    Sfx.instance
      ..play(Sound.flip)
      ..medium();
    _c.forward().whenComplete(widget.onFlipped);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _flip,
      child: AnimatedBuilder(
        animation: _turn,
        builder: (_, _) {
          final angle = _turn.value * pi;
          final showFront = angle > pi / 2;
          // Lift the card a little mid-flip.
          final lift = 1 + .08 * sin(_c.value * pi);
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0012)
              ..scaleByDouble(lift, lift, 1, 1)
              ..rotateY(angle),
            child: SizedBox(
              height: widget.height,
              width: double.infinity,
              child: showFront
                  ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: _face(widget.front, front: true))
                  : _face(const _CardBack(), front: false),
            ),
          );
        },
      ),
    );
  }

  Widget _face(Widget child, {required bool front}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: front ? AppColors.cardFront : null,
        gradient: front
            ? null
            : const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [AppColors.cardBack1, AppColors.cardBack2],
              ),
        border: Border.all(color: front ? AppColors.gold : AppColors.sand.withValues(alpha: .8), width: 4),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .4), blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(26), child: child),
    );
  }
}

/// The back of every card: a Sadu-inspired geometric pattern (drawn in code,
/// no text in images) with a big question mark.
class _CardBack extends StatelessWidget {
  const _CardBack();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _PatternPainter()),
        Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.cream,
              border: Border.all(color: AppColors.ink, width: 4),
            ),
            alignment: Alignment.center,
            child: const Text(
              '؟',
              style: TextStyle(fontFamily: AppFonts.display, fontSize: 84, height: 1.4, color: AppColors.cardBack2),
            ),
          ),
        ),
      ],
    );
  }
}

class _PatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: .14);
    final line = Paint()
      ..color = AppColors.ink.withValues(alpha: .18)
      ..strokeWidth = 3;
    const step = 34.0;
    // Rows of diamonds with stripes between them.
    for (double y = 10; y < size.height; y += step) {
      final odd = ((y / step).floor()).isOdd;
      for (double x = odd ? step / 2 : 0; x < size.width + step; x += step) {
        final d = Path()
          ..moveTo(x, y - 9)
          ..lineTo(x + 9, y)
          ..lineTo(x, y + 9)
          ..lineTo(x - 9, y)
          ..close();
        canvas.drawPath(d, p);
      }
      canvas.drawLine(Offset(0, y + step / 2), Offset(size.width, y + step / 2), line);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
