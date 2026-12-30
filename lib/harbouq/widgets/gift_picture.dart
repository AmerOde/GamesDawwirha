import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../game/models.dart' show playerAvatars;
import '../../widgets/art_image.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/medal.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/portrait_frame.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../engine/ranks.dart';

/// What a rank brings, as a picture: so many lenses, a frame with somebody in
/// it, or a sign for what gets easier.
class GiftPicture extends StatelessWidget {
  const GiftPicture(this.gift, {super.key, this.size = 56});
  final Gift gift;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: switch (gift) {
        Gift(:final frame?) => PlayerAvatar(
          emoji: '',
          avatar: PortraitFrame.put(playerAvatars[frame.index * 2 % playerAvatars.length], frame),
          color: const Color(0xFF7A45D8),
          size: size * .92,
        ),
        Gift(perk: Perk.time) => ArtImage(GameArt.hourglass, height: size * .92),
        Gift(perk: Perk.heart) => TokenRow.heart(size: size * .84),
        Gift(perk: Perk.spare) => Medal.icon(Icons.shield_rounded, size: size * .86, look: SlabLook.right),
        Gift(perk: Perk.lens) => _Lenses(size, 'هدية'),
        _ => _Lenses(size, '+${gift.lenses}'),
      },
    ),
  );
}

class _Lenses extends StatelessWidget {
  const _Lenses(this.size, this.text);
  final double size;
  final String text;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      ArtImage(GameArt.magnifier, height: size * .9),
      // Too small to be read, where there are words beside it.
      if (size > 40)
        PositionedDirectional(
          end: -size * .06,
          bottom: -size * .02,
          child: Slab(
            look: SlabLook.wrong,
            radius: size * .16,
            depth: 2,
            padding: EdgeInsets.symmetric(horizontal: size * .09),
            child: Text(
              text,
              textDirection: TextDirection.ltr,
              style: AppText.big.copyWith(fontSize: size * .27, height: 1.3, color: Colors.white),
            ),
          ),
        ),
    ],
  );
}
