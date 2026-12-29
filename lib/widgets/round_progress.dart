import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'slab.dart';
import 'step_coins.dart';

/// "الجولة 3 / 5" on a plate, with a coin per round. Reads right to left.
/// A long party on a narrow phone gets a smaller plate.
class RoundProgress extends StatelessWidget {
  const RoundProgress({super.key, required this.current, required this.total, this.allDone = false});

  /// Zero-based index of the round being played.
  final int current;
  final int total;

  /// True on the scoreboard, where the current round is already over.
  final bool allDone;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Slab(
      look: SlabLook.night,
      radius: 22,
      depth: 3,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 3, 8, 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('الجولة ${current + 1} / $total', style: AppText.big.copyWith(fontSize: 18, color: AppColors.sand)),
          const SizedBox(width: 10),
          ExcludeSemantics(
            child: StepCoins(count: total, index: allDone ? current + 1 : current, lit: !allDone, gap: total > 6 ? 5 : 10),
          ),
        ],
      ),
    ),
  );
}
