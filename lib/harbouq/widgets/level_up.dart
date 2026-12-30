import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/achievements.dart' show nextTitle, titleFor;
import '../engine/ranks.dart';
import 'gift_picture.dart';
import 'rank_plate.dart';

/// The player's level went up: rays, the new number slammed in on its medal,
/// the title that comes with it (or the one to go for), and the present.
class LevelUp extends StatelessWidget {
  const LevelUp({super.key, required this.level, this.gifts = const [], required this.onTap});
  final int level;

  /// More than one, when more than one level was taken at once.
  final List<Gift> gifts;
  final VoidCallback onTap;

  static const _light = Color(0xFFB57CFF), _rays = 430.0;

  /// Not every level has a title of its own.
  bool get _newTitle => titleFor(level) != titleFor(level - max(1, gifts.length));

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: ColoredBox(
      color: const Color(0xF2120A26),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ShowTitle('مستوى جديد!', size: 54).animate().fadeIn(duration: 200.ms).slideY(begin: -.6, curve: Curves.easeOutBack, duration: 500.ms),
          const SizedBox(height: 14),
          SizedBox.square(
            dimension: 200,
            child: OverflowBox(
              maxWidth: _rays,
              maxHeight: _rays,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SunRays(size: _rays, color: _light, rays: 16).animate().fadeIn(duration: 400.ms),
                  SizedBox.square(
                    dimension: 320,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(stops: const [.4, 1], colors: [_light.withValues(alpha: .6), _light.withValues(alpha: 0)]),
                      ),
                    ),
                  ),
                  Medal.text('$level', size: 178, core: RankPlate.core)
                      .animate()
                      .scale(begin: const Offset(2.6, 2.6), end: const Offset(1, 1), curve: Curves.easeInCubic, duration: 300.ms)
                      .fadeIn(duration: 150.ms)
                      .then()
                      .shake(hz: 5, rotation: .04, duration: 300.ms)
                      .restless((a) => a.scaleXY(begin: 1, end: 1.06, duration: 700.ms, curve: Curves.easeInOut)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (_newTitle) ...[
            Text('لقبك الجديد', style: AppText.body.copyWith(color: AppColors.sand)).animate(delay: 400.ms).fadeIn(),
            const SizedBox(height: 4),
            Slab(
              look: SlabLook.gold,
              radius: 20,
              depth: 6,
              padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 3),
              child: Text(titleFor(level), style: AppText.big.copyWith(fontSize: 32, color: AppColors.ink)),
            ).animate(delay: 450.ms).fadeIn(duration: 150.ms).scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 800.ms),
          ] else if (nextTitle(level) case (:final level, :final title))
            Text('بالمستوى $level يصير لقبك «$title»', style: AppText.body.copyWith(fontSize: 18, color: AppColors.sand)).animate(delay: 400.ms).fadeIn(),
          if (gifts.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Present(gifts.last).animate(delay: 800.ms).fadeIn(duration: 200.ms).slideY(begin: .4, curve: Curves.easeOutBack, duration: 420.ms),
          ],
          const SizedBox(height: 26),
          Text('اضغط للمتابعة', style: AppText.small.copyWith(color: Colors.white60)).animate(delay: 1200.ms).fadeIn(),
        ],
      ),
    ),
  ).animate().fadeIn(duration: 220.ms);
}

/// What the new level brings.
class _Present extends StatelessWidget {
  const _Present(this.gift);
  final Gift gift;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 26),
    child: Slab(
      look: SlabLook.night,
      radius: 22,
      rim: AppColors.gold,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          GiftPicture(gift, size: 70),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('هديتك', style: AppText.small.copyWith(fontSize: 14.5, color: AppColors.sand)),
                Text(gift.title, style: AppText.big.copyWith(fontSize: 24, height: 1.25, color: AppColors.gold)),
                Text(gift.says, style: AppText.small.copyWith(fontSize: 15, height: 1.35, color: AppColors.cream)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
