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
  Widget build(BuildContext context) => Opacity(
    opacity: down,
    child: Transform.rotate(
      angle: angle,
      child: Transform.scale(scale: 2.6 - 1.6 * Curves.easeIn.transform(down), child: child),
    ),
  );
}

/// What a red rubber stamp leaves.
class InkStamp extends StatelessWidget {
  const InkStamp(this.text, {super.key, this.size = 31, this.paper = const Color(0xFFFFF7E3)});
  final String text;
  final double size;
  final Color paper;

  static const red = Color(0xFFE0303F);

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(size * .39, size * .06, size * .39, 0),
    decoration: BoxDecoration(
      color: paper.withValues(alpha: .93),
      borderRadius: BorderRadius.circular(size * .29),
      border: Border.all(color: red, width: size * .13),
    ),
    child: Text(
      text,
      style: AppText.logo.copyWith(fontSize: size, height: 1.25, color: red),
    ),
  );
}
