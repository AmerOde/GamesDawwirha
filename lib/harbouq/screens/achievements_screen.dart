import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../../widgets/woven_title.dart';
import '../engine/achievements.dart';
import '../engine/progress.dart';
import '../host/harbouq.dart';
import '../widgets/rank_plate.dart';
import '../widgets/thing.dart';

/// The player's title, numbers and achievements.
class HarbouqAchievementsScreen extends ConsumerWidget {
  const HarbouqAchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final earned = achievements.where((a) => p.earned.contains(a.id)).length;
    // Unlocked first, then the closest to unlocking.
    final ordered = [...achievements]
      ..sort((a, b) {
        final ea = p.earned.contains(a.id), eb = p.earned.contains(b.id);
        if (ea != eb) return ea ? -1 : 1;
        return b.progress(p).compareTo(a.progress(p));
      });
    // It scrolls on behind the bars of the phone.
    final bars = MediaQuery.paddingOf(context);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: ListView(
          padding: EdgeInsets.fromLTRB(14, bars.top + 8, 14, bars.bottom + 24),
          children: [
            Row(
              children: [
                GameIconButton.back(context),
                const SizedBox(width: 8),
                const Expanded(child: Center(child: ShowTitle('إنجازاتي', size: 40))),
                const SizedBox(width: 6),
                CountPlate('$earned/${achievements.length}', sign: Image.asset(GameArt.trophy, height: 27, filterQuality: FilterQuality.medium)),
              ],
            ),
            const SizedBox(height: 14),
            _RankCard(progress: p).animate().fadeIn(duration: 200.ms).slideY(begin: .15, curve: Curves.easeOutBack),
            const SizedBox(height: 22),
            _Stats(progress: p).animate(delay: 120.ms).fadeIn(),
            const SizedBox(height: 16),
            const WovenTitle('الإنجازات'),
            const SizedBox(height: 10),
            for (final (i, a) in ordered.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _AchievementTile(achievement: a, progress: p),
              ).animate(delay: (40 * min(i, 6)).ms).fadeIn(duration: 200.ms).slideX(begin: .1, curve: Curves.easeOutCubic),
          ],
        ),
      ),
    );
  }
}

/// The title of the player on a card, between the medal of the level and حربوق.
class _RankCard extends StatelessWidget {
  const _RankCard({required this.progress});
  final HarbouqProgress progress;

  static const _medal = 88.0, _host = 112.0;

  @override
  Widget build(BuildContext context) {
    final p = progress, next = nextTitle(p.playerLevel);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ShowCard(
          color: const Color(0xFF7A45D8),
          fit: CardFit.hug,
          high: 66,
          padding: const EdgeInsets.fromLTRB(10, 11, 10, 6),
          band: Padding(
            padding: const EdgeInsetsDirectional.only(start: _medal + 6, end: _host - 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text('لقبك', style: AppText.small.copyWith(fontSize: 14, height: 1.1, color: const Color(0xFFFFEFC9))),
                  ShowTitle.cream(p.title, size: 29),
                ],
              ),
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: _medal - 4, end: _host - 18),
                child: Column(
                  spacing: 2,
                  children: [
                    FillBar(p.xpForNextLevel == 0 ? 0 : p.xpIntoLevel / p.xpForNextLevel, color: AppColors.gold, high: 16),
                    Text(
                      '${p.xpIntoLevel}/${p.xpForNextLevel} XP',
                      textDirection: TextDirection.ltr,
                      style: AppText.small.copyWith(fontSize: 13.5, color: const Color(0xFF8A5520)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Text(
                next == null ? 'وصلت أعلى لقب!' : 'اللقب الجاي: ${next.title} (المستوى ${next.level})',
                style: AppText.button.copyWith(fontSize: 15.5, color: AppColors.ink),
              ),
            ],
          ),
        ),
        PositionedDirectional(
          start: 12,
          top: 18,
          child: Medal.text('${p.playerLevel}', size: _medal, core: RankPlate.core),
        ),
        const PositionedDirectional(
          end: 6,
          top: -14,
          child: HarbouqMedal(mood: HarbouqMood.cheer, size: _host),
        ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.progress});
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final answered = p.stat(Stat.correct) + p.stat(Stat.wrong);
    final accuracy = answered == 0 ? '—' : '${(100 * p.stat(Stat.correct) / answered).round()}٪';
    Widget art(String file) => Image.asset(file, filterQuality: FilterQuality.medium);
    final tiles = [
      _Stat(Medal.icon(Icons.check_rounded, size: 34, look: SlabLook.right), 'أجوبة صح', '${p.stat(Stat.correct)}'),
      _Stat(art(GameArt.magnifier), 'الدقة', accuracy),
      _Stat(const Thing('🔥', size: _Stat.high), 'أطول سلسلة', '${p.stat(Stat.bestStreak)}'),
      _Stat(art(GameArt.lightning), 'أجوبة سريعة', '${p.stat(Stat.fast)}'),
      _Stat(const TokenRow.star(size: 38), 'مراحل كاملة', '${p.perfectLevels}'),
      _Stat(art(GameArt.mystery), 'قضايا محلولة', '${p.stat(Stat.cases)}'),
      _Stat(art(GameArt.daily), 'تحدي اليوم', '${p.stat(Stat.dailies)}'),
      _Stat(art(GameArt.duel), 'تحديات', '${p.stat(Stat.duels)}'),
    ];
    return Column(
      spacing: 20,
      children: [
        for (var r = 0; r < tiles.length; r += 4) Row(spacing: 7, children: [for (final tile in tiles.skip(r).take(4)) Expanded(child: tile)]),
      ],
    );
  }
}

/// A number of the player's, under its picture.
class _Stat extends StatelessWidget {
  const _Stat(this.sign, this.label, this.value);
  final Widget sign;
  final String label, value;

  static const high = 42.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Slab(
        look: SlabLook.violet,
        radius: 17,
        padding: const EdgeInsets.fromLTRB(5, high * .62, 5, 3),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: AppText.big.copyWith(fontSize: 25, height: 1.25, color: AppColors.gold)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: AppText.small.copyWith(fontSize: 13.5, height: 1.2, color: AppColors.cream)),
              ),
            ],
          ),
        ),
      ),
      Positioned(
        top: -high * .38,
        height: high,
        child: Center(child: sign),
      ),
    ],
  );
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.progress});
  final Achievement achievement;
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final a = achievement, done = progress.earned.contains(a.id);
    final sign = Thing(a.emoji, size: 34);
    return Slab(
      look: done ? SlabLook.violet : SlabLook.night,
      rim: done ? AppColors.gold : null,
      radius: 20,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 11, 7),
      child: Row(
        spacing: 11,
        children: [
          Medal(
            size: 64,
            look: done ? SlabLook.gold : SlabLook.off,
            core: done ? SlabLook.paper : SlabLook.night,
            child: done ? sign : Opacity(opacity: .4, child: sign),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: AppText.big.copyWith(fontSize: 21, height: 1.25, color: done ? AppColors.gold : AppColors.cream)),
                Text(a.goalText, style: AppText.small.copyWith(fontSize: 14, height: 1.3, color: done ? AppColors.cream : const Color(0xFFC3B6E0))),
                if (!done && a.goal > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(child: FillBar(a.progress(progress), color: SlabLook.right.face, high: 12)),
                        Text(
                          '${a.value(progress).clamp(0, a.goal)}/${a.goal}',
                          textDirection: TextDirection.ltr,
                          style: AppText.small.copyWith(fontSize: 13, color: AppColors.cream),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              if (done) Medal.icon(Icons.check_rounded, size: 30, look: SlabLook.right),
              if (a.xp > 0)
                Text(
                  '\u2066+${a.xp} XP\u2069',
                  style: AppText.big.copyWith(fontSize: 14.5, height: 1.2, color: done ? AppColors.gold : const Color(0xFFC3B6E0)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
