import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'game_icon.dart';

/// The deep-purple panel with a gold rim used for info cards.
class GoldPanel extends StatelessWidget {
  const GoldPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 22});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.gold, width: 2.5),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2868), Color(0xFF2E1846)]),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 12, offset: const Offset(0, 5)),
          BoxShadow(color: AppColors.gold.withValues(alpha: .15), blurRadius: 14),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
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
