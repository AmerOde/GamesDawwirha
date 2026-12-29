import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';

/// A card that flips in 3D from its [back] to its [front] when tapped.
class FlipCard extends StatefulWidget {
  const FlipCard({super.key, required this.front, required this.back, required this.onFlipped, this.height = 300});

  final Widget front, back;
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
              child: showFront ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: widget.front) : widget.back,
            ),
          );
        },
      ),
    );
  }
}
