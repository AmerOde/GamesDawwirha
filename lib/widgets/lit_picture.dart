import 'package:flutter/material.dart';

/// A picture with its light [on], or grey and in the dark when it is off.
class LitPicture extends StatelessWidget {
  const LitPicture({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: const Duration(milliseconds: 260),
    child: child,
    builder: (_, light, child) => ColorFiltered(colorFilter: ColorFilter.matrix(_matrix(.12 + .88 * light, .42 + .58 * light)), child: child),
  );

  /// [color] of 0 is grey, [light] of 0 is black.
  static List<double> _matrix(double color, double light) {
    const r = .2126, g = .7152, b = .0722;
    List<double> row(double pr, double pg, double pb) => [
      light * (r * (1 - color) + pr * color),
      light * (g * (1 - color) + pg * color),
      light * (b * (1 - color) + pb * color),
      0,
      0,
    ];
    return [...row(1, 0, 0), ...row(0, 1, 0), ...row(0, 0, 1), 0, 0, 0, 1, 0];
  }
}
