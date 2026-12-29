import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/show_card.dart';
import '../../widgets/slab.dart';

/// A sheet out of a file, in a golden frame: what it is on a plate at its
/// upper edge, and a picture that leans over its corner.
class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.color, required this.label, this.art, this.padding = const EdgeInsets.fromLTRB(16, 20, 16, 9), required this.child});
  final Color color;
  final String label;
  final String? art;
  final EdgeInsetsGeometry padding;
  final Widget child;

  /// How far the plate sticks out above the card, and how high the picture is.
  static const plate = 16.0, _art = 58.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: plate),
        child: ShowCard(color: color, fit: CardFit.hug, padding: padding, child: child),
      ),
      Slab(
        look: SlabLook.of(color, text: Colors.white),
        radius: 13,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Text(label, style: AppText.big.copyWith(fontSize: 20, height: 1.45, color: Colors.white)),
      ),
      if (art case final art?)
        PositionedDirectional(
          top: -4,
          end: 8,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: -.14,
              child: Image.asset(art, height: _art, filterQuality: FilterQuality.medium),
            ),
          ),
        ),
    ],
  );
}
