import 'package:flutter/material.dart';

import '../../content/packs.dart';
import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/content_pictures.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../../widgets/woven_title.dart';

/// Over a part of what can be set.
class SetupTitle extends StatelessWidget {
  const SetupTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 9), child: WovenTitle(text, size: 27));
}

/// One of two or three to pick from. The one that is picked is lit.
class SetupChoice extends StatelessWidget {
  const SetupChoice({super.key, required this.label, required this.selected, required this.onTap, this.picture, this.sub});
  final String label;
  final Widget? picture;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  static final _lit = SlabLook.of(AppColors.orange, text: Colors.white);

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: PressSlab(
      look: selected ? _lit : SlabLook.night,
      rim: selected ? AppColors.gold : null,
      radius: 20,
      quiet: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            if (picture case final picture?) ...[picture, const SizedBox(height: 4)],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AppText.big.copyWith(fontSize: 21, height: 1.3, color: selected ? Colors.white : AppColors.cream)),
            ),
            if (sub case final sub?) Text(sub, style: AppText.small.copyWith(fontSize: 14.5, height: 1.25, color: selected ? Colors.white : AppColors.sand)),
          ],
        ),
      ),
    ),
  );
}

/// A pack of questions: its sign on a coin, and its name.
class PackChip extends StatelessWidget {
  const PackChip({super.key, required this.pack, required this.selected, required this.featured, required this.onTap});
  final ContentPack pack;
  final bool selected;

  /// The one to look at now: it gets a star and a gold rim.
  final bool featured;
  final VoidCallback onTap;

  static const _coin = 40.0;

  @override
  Widget build(BuildContext context) {
    final look = !pack.on
        ? SlabLook.off
        : selected
        ? SlabLook.right
        : SlabLook.violet;
    return Semantics(
      button: true,
      selected: selected,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PressSlab(
            look: look,
            rim: featured ? AppColors.gold : null,
            radius: 19,
            depth: 5,
            // What says that it is closed has a sound of its own.
            quiet: !pack.on,
            onTap: onTap,
            padding: const EdgeInsetsDirectional.fromSTEB(5, 3, 13, 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 7,
              children: [
                Medal(
                  size: _coin,
                  look: pack.on ? SlabLook.gold : SlabLook.off,
                  core: SlabLook.night,
                  child: pack.art == null
                      ? Text(pack.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 18, height: 1.2))
                      : ContentPictures(
                          child: GameIcon(emoji: pack.emoji, asset: pack.art, size: 23, light: pack.on ? 1 : .5),
                        ),
                ),
                Text(pack.name, style: AppText.big.copyWith(fontSize: 19, height: 1.3, color: look.text)),
                if (!pack.on) Icon(Icons.lock_rounded, size: 18, color: look.text),
              ],
            ),
          ),
          if (featured) PositionedDirectional(top: -10, start: -6, child: IgnorePointer(child: ArtImage(GameArt.star, width: 26, height: 26))),
        ],
      ),
    );
  }
}
