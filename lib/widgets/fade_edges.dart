import 'package:flutter/material.dart';

/// Fades a scrolling list out at its top and bottom edges, so items slide
/// away softly instead of being cut flat against a title or a button.
class FadeEdges extends StatelessWidget {
  const FadeEdges({super.key, required this.child, this.top = .03, this.bottom = .07});

  final Widget child;

  /// Fraction of the height used for each fade.
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
        stops: [0, top, 1 - bottom, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
