import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';

/// The button that asks حربوق for a hint, with how many of them are left. It
/// hangs on his ring.
class HintPill extends StatelessWidget {
  const HintPill({super.key, required this.left, required this.onTap});
  final int left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: left > 0 ? SlabLook.gold : SlabLook.off,
    radius: 17,
    depth: 5,
    quiet: true,
    onTap: left > 0 ? onTap : null,
    padding: const EdgeInsetsDirectional.fromSTEB(5, 1, 6, 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        const ArtImage(GameArt.bulb, width: 27, height: 27),
        Text('تلميح', style: AppText.button.copyWith(fontSize: 17, color: left > 0 ? AppColors.ink : SlabLook.off.text)),
        Medal.text('$left', size: 24, look: left > 0 ? SlabLook.wrong : SlabLook.off),
      ],
    ),
  );
}
