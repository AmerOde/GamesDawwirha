import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';

/// The button that asks حربوق for a hint, with how many lenses there are for
/// it. It hangs on his ring.
class HintPill extends StatelessWidget {
  const HintPill({super.key, required this.left, required this.onTap, this.on = true}) : _lens = true;

  /// The one hint that comes with what is played: it takes no lens.
  const HintPill.own({super.key, required this.on, required this.onTap}) : left = on ? 1 : 0, _lens = false;

  final bool _lens;

  /// The lenses there are.
  final int left;

  /// Whether there is still something to give away about the challenge.
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressSlab(
    look: on ? SlabLook.gold : SlabLook.off,
    radius: 17,
    depth: 5,
    quiet: true,
    onTap: on ? onTap : null,
    padding: const EdgeInsetsDirectional.fromSTEB(5, 1, 6, 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        ArtImage(_lens ? GameArt.magnifier : GameArt.bulb, width: 27, height: 27),
        Text(_lens ? 'عدسة' : 'تلميح', style: AppText.button.copyWith(fontSize: 17, color: on ? AppColors.ink : SlabLook.off.text)),
        Medal.text('$left', size: 24, look: on && left > 0 ? SlabLook.wrong : SlabLook.off),
      ],
    ),
  );
}
