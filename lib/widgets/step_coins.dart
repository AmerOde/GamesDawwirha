import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import 'juice.dart';
import 'medal.dart';
import 'slab.dart';

/// The steps of something on one line of coins: those that are done have a
/// check, the one it is at now is golden, the rest still wait in the dark.
/// Where there is no room for them all of them get smaller.
class StepCoins extends StatelessWidget {
  const StepCoins({super.key, required this.count, required this.index, this.size = 24, this.marks = const [], this.gap = 7, this.lit = true});

  final int count;

  /// The step it is at, from 0. At [count] all of it is done.
  final int index;
  final double size;

  /// Per step that is done: whether it went well. Without it, all of them did.
  final List<bool> marks;

  /// Between two coins, where the line shows.
  final double gap;

  /// Whether the step it is at has begun.
  final bool lit;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '${min(index + 1, count)} من $count',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) Container(width: gap, height: size * .22, color: i < index || (i == index && lit) ? AppColors.gold : const Color(0xFF4A3478)),
            _coin(i),
          ],
        ],
      ),
    ),
  );

  Widget _coin(int i) {
    if (i < index) {
      return marks.elementAtOrNull(i) ?? true
          ? Medal.icon(Icons.check_rounded, size: size, look: SlabLook.right)
          : Medal.icon(Icons.close_rounded, size: size, look: SlabLook.wrong);
    }
    if (i > index || !lit) return Medal.text('${i + 1}', size: size, look: SlabLook.off);
    return Medal.text('${i + 1}', size: size * 1.25).restless((a) => a.scaleXY(begin: 1, end: 1.12, duration: 700.ms, curve: Curves.easeInOut));
  }
}
