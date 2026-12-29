import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/achievements.dart' show titleFor;
import 'rank_plate.dart';

/// The player's level went up: rays, the new number slammed in on its medal,
/// and the title that goes with it.
class LevelUp extends StatelessWidget {
  const LevelUp({super.key, required this.level, required this.onTap});
  final int level;
  final VoidCallback onTap;

  static const _light = Color(0xFFB57CFF), _rays = 430.0;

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
                      .then()
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .scaleXY(begin: 1, end: 1.06, duration: 700.ms, curve: Curves.easeInOut),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('لقبك الجديد', style: AppText.body.copyWith(color: AppColors.sand)).animate(delay: 400.ms).fadeIn(),
          const SizedBox(height: 4),
          Slab(
            look: SlabLook.gold,
            radius: 20,
            depth: 6,
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 3),
            child: Text(titleFor(level), style: AppText.big.copyWith(fontSize: 32, color: AppColors.ink)),
          ).animate(delay: 450.ms).fadeIn(duration: 150.ms).scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 800.ms),
          const SizedBox(height: 26),
          Text('اضغط للمتابعة', style: AppText.small.copyWith(color: Colors.white60)).animate(delay: 1200.ms).fadeIn(),
        ],
      ),
    ),
  ).animate().fadeIn(duration: 220.ms);
}
