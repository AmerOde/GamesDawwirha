import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../engine/progress.dart';

/// The player's level on a medal, with the title that goes with it and how far
/// it is to the next one.
class RankPlate extends StatelessWidget {
  const RankPlate(this.progress, {super.key, this.high = 48, this.gained = 0});
  final HarbouqProgress progress;
  final double high;

  /// What of it has just been earned: the bar fills up by that much.
  final int gained;

  /// What the medal of a level is made of.
  static const core = SlabLook(light: Color(0xFFB98BFF), face: Color(0xFF7A45D8), side: Color(0xFF3B1A7E), text: Colors.white);

  @override
  Widget build(BuildContext context) {
    final p = progress, medal = high + 10, of = max(1, p.xpForNextLevel);
    return SizedBox(
      height: medal,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: medal * .45),
            child: Slab(
              look: SlabLook.night,
              radius: 17,
              depth: 3,
              rim: AppColors.gold,
              padding: EdgeInsetsDirectional.fromSTEB(medal * .55 + 5, 1, 9, 5),
              child: SizedBox(
                height: high - 14,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // At the two ends, and together smaller where there is no
                    // room for that.
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) => FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: c.maxWidth),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              spacing: 6,
                              children: [
                                Text(
                                  p.title,
                                  textScaler: TextScaler.noScaling,
                                  style: AppText.big.copyWith(fontSize: 19, height: 1.25, color: AppColors.gold),
                                ),
                                Text(
                                  '${p.xpIntoLevel}/${p.xpForNextLevel} XP',
                                  textDirection: TextDirection.ltr,
                                  textScaler: TextScaler.noScaling,
                                  style: AppText.small.copyWith(fontSize: 15.2, height: 1.2, color: AppColors.cream),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      // With a new level it starts from the empty bar of that.
                      tween: Tween(begin: max(0, p.xpIntoLevel - gained) / of, end: p.xpIntoLevel / of),
                      duration: Duration(milliseconds: gained == 0 ? 0 : 3200),
                      curve: const Interval(.65, 1, curve: Curves.easeInOutCubic),
                      builder: (_, full, _) => FillBar(full, color: AppColors.gold, high: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Medal.text('${p.playerLevel}', size: medal, core: core),
        ],
      ),
    );
  }
}

/// How many there are of something, on a plate: of stars, when there is no
/// other [sign].
class CountPlate extends StatelessWidget {
  const CountPlate(this.text, {super.key, this.sign = const TokenRow.star(size: 26)});
  final String text;
  final Widget sign;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.night,
    radius: 17,
    depth: 3,
    rim: AppColors.gold,
    padding: const EdgeInsetsDirectional.fromSTEB(7, 3, 10, 3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        sign,
        Text(text, style: AppText.big.copyWith(fontSize: 21, height: 1.35)),
      ],
    ),
  );
}
