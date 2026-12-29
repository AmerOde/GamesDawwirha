import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Brings [child] down on the paper with a bang: [down] is 0 before it is
/// there and 1 when it is on it. It lies [angle] askew.
class StampDown extends StatelessWidget {
  const StampDown({super.key, required this.down, this.angle = .19, required this.child});
  final double down;
  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stamp = Transform.rotate(
      angle: angle,
      child: Transform.scale(scale: 2.6 - 1.6 * Curves.easeIn.transform(down), child: child),
    );
    // Once it is on the paper it is a part of it, and on no layer of its own.
    return down < 1 ? Opacity(opacity: down, child: stamp) : stamp;
  }
}

/// What a rubber stamp leaves, a red one most of the time.
class InkStamp extends StatelessWidget {
  const InkStamp(this.text, {super.key, this.size = 31, this.paper = const Color(0xFFFFF7E3), this.ink = red});
  final String text;
  final double size;
  final Color paper, ink;

  static const red = Color(0xFFE0303F), green = Color(0xFF16845F);

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(size * .39, size * .06, size * .39, 0),
    decoration: BoxDecoration(
      color: paper.withValues(alpha: .93),
      borderRadius: BorderRadius.circular(size * .29),
      border: Border.all(color: ink, width: size * .13),
    ),
    child: Text(
      text,
      style: AppText.logo.copyWith(fontSize: size, height: 1.25, color: ink),
    ),
  );
}
