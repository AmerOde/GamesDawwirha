import 'package:flutter/material.dart';

import '../../../widgets/art_image.dart';
import '../../../widgets/game_icon.dart';

/// The scroll that a dare is written on, between two golden rods. It comes
/// rolled up: [open] is how much of the paper is out, 0 to 1.
class VerdictScroll extends StatelessWidget {
  const VerdictScroll({super.key, required this.width, required this.paper, required this.open, required this.child});

  final double width;

  /// How long the paper is when all of it is out.
  final double paper;
  final double open;

  /// What is on the paper. It has the whole sheet: see [margin].
  final Widget child;

  /// How it is painted: this wide, with rods this high.
  static const _wide = 958.0, _top = 190.0, _bottom = 188.0;

  /// The torn sides of the paper take this much of the width on either side.
  static double margin(double width) => width * .165;

  /// How high the scroll is while it is shut.
  static double shut(double width) => width * (_top + _bottom) / _wide;

  /// Where the middle of the upper rod is.
  static double rod(double width) => width * 98 / _wide;

  /// Where the paper begins.
  static double sheet(double width) => width * _top / _wide;

  @override
  Widget build(BuildContext context) {
    final top = sheet(width), out = paper * open;
    Widget art(String asset) => Image(
      image: artFor(context, asset, wide: width),
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const _Plain(),
    );
    return SizedBox(
      width: width,
      height: shut(width) + paper,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: width * .13,
            right: width * .13,
            top: top * .5,
            height: out + top,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 34, offset: Offset(0, 14))],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top - 1,
            height: out + 2,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: paper + 2,
                maxHeight: paper + 2,
                child: Stack(fit: StackFit.expand, children: [art(GameArt.scrollPaper), child]),
              ),
            ),
          ),
          Positioned(left: 0, right: 0, top: 0, height: top, child: art(GameArt.scrollTop)),
          Positioned(left: 0, right: 0, top: top + out, height: width * _bottom / _wide, child: art(GameArt.scrollBottom)),
        ],
      ),
    );
  }
}

/// In place of a picture that is missing.
class _Plain extends StatelessWidget {
  const _Plain();

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Color(0xFFFFE8C2));
}
