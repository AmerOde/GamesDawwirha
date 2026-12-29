import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'game_icon.dart';
import 'slab.dart';

/// The thick, deep-purple panel with a golden rim used for info cards.
class GoldPanel extends StatelessWidget {
  const GoldPanel({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.radius = 22});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  static const look = SlabLook(light: Color(0xFF583080), face: Color(0xFF331A55), side: Color(0xFF7A4508));

  @override
  Widget build(BuildContext context) => Slab(look: look, radius: radius, rim: AppColors.gold, wide: 2.6, gloss: false, padding: padding, child: child);
}

/// A small gold-rimmed card: an icon, a label and a big value (or any widget).
class StatTile extends StatelessWidget {
  const StatTile({super.key, this.icon = '', this.art, this.head, required this.label, this.value, this.content});

  final String icon;

  /// The picture that takes the place of [icon].
  final String? art;

  /// Something else in its place, 30 high.
  final Widget? head;
  final String label;
  final String? value;
  final Widget? content;

  @override
  Widget build(BuildContext context) {
    return GoldPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // As high as the emoji it stands for, so that all tiles in a row are.
          if (art == null && head == null)
            Text(icon, style: const TextStyle(fontSize: 20, height: 1.1))
          else
            SizedBox(
              height: 22,
              child: OverflowBox(
                maxHeight: 32,
                alignment: Alignment.bottomCenter,
                child: head ?? GameIcon(emoji: icon, asset: art, size: 26),
              ),
            ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: AppText.small.copyWith(fontSize: 14, color: AppColors.cream), maxLines: 1),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 34,
            child: Center(
              child: content ?? FittedBox(child: Text(value ?? '', style: AppText.big.copyWith(fontSize: 28, height: 1.1))),
            ),
          ),
        ],
      ),
    );
  }
}

/// The gold frame with a curtain and two lanterns, holding a title or a name.
class LanternFrame extends StatelessWidget {
  const LanternFrame({super.key, required this.width, required this.child});

  final double width;
  final Widget child;

  /// The artwork is 432×200.
  static const _aspect = 432 / 200;

  @override
  Widget build(BuildContext context) {
    final height = width / _aspect;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: Image.asset(GameArt.lanternFrame, fit: BoxFit.fill)),
          Padding(
            // Inside the rim, clear of the lanterns and the curtain.
            padding: EdgeInsets.fromLTRB(width * .21, height * .3, width * .21, height * .13),
            child: Center(child: FittedBox(child: child)),
          ),
        ],
      ),
    );
  }
}
