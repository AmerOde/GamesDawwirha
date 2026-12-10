import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/night_background.dart';
import '../engine/achievements.dart';
import '../engine/progress.dart';
import '../host/harbouq.dart';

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
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  GameIconButton.back(context),
                  const SizedBox(width: 10),
                  Expanded(child: Text('إنجازاتي', style: AppText.title.copyWith(fontSize: 30))),
                  Text('🏅 $earned / ${achievements.length}', style: AppText.button.copyWith(fontSize: 18, color: AppColors.gold)),
                ],
              ),
              const SizedBox(height: 10),
              _TitleCard(progress: p).animate().fadeIn().slideY(begin: .2),
              const SizedBox(height: 12),
              _Stats(progress: p).animate(delay: 150.ms).fadeIn(),
              const SizedBox(height: 16),
              Text('الإنجازات', style: AppText.big.copyWith(fontSize: 22, color: AppColors.gold)),
              const SizedBox(height: 8),
              for (final (i, a) in ordered.indexed) ...[
                _AchievementTile(achievement: a, progress: p).animate(delay: (40 * i).ms).fadeIn().slideX(begin: .1),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TitleCard extends StatelessWidget {
  const _TitleCard({required this.progress});
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final next = nextTitle(p.playerLevel);
    final f = p.xpForNextLevel == 0 ? 0.0 : p.xpIntoLevel / p.xpForNextLevel;
    return GoldPanel(
      child: Row(
        children: [
          const Harbouq(mood: HarbouqMood.cheer, size: 90),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('لقبك', style: AppText.small.copyWith(color: AppColors.cream)),
                Text(p.title, style: AppText.title.copyWith(fontSize: 30, color: AppColors.gold)),
                Text('المستوى ${p.playerLevel}', style: AppText.button.copyWith(fontSize: 16)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: f.clamp(0, 1),
                    minHeight: 9,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  next == null ? 'وصلت أعلى لقب! 👑' : 'اللقب الجاي: ${next.title} (المستوى ${next.level})',
                  style: AppText.small.copyWith(fontSize: 13, color: AppColors.turquoise),
                ),
              ],
            ),
          ),
        ],
      ),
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
    final tiles = [
      ('✅', 'أجوبة صح', '${p.stat(Stat.correct)}'),
      ('🎯', 'الدقة', accuracy),
      ('🔥', 'أطول سلسلة', '${p.stat(Stat.bestStreak)}'),
      ('⚡', 'أجوبة سريعة', '${p.stat(Stat.fast)}'),
      ('⭐', 'مراحل كاملة', '${p.perfectLevels}'),
      ('🕵️', 'قضايا محلولة', '${p.stat(Stat.cases)}'),
      ('☀️', 'تحدي اليوم', '${p.stat(Stat.dailies)}'),
      ('⚔️', 'تحديات', '${p.stat(Stat.duels)}'),
    ];
    return Column(
      children: [
        for (var r = 0; r < tiles.length; r += 4) ...[
          Row(
            children: [
              for (var c = r; c < r + 4; c++) ...[
                if (c > r) const SizedBox(width: 6),
                Expanded(
                  child: StatTile(icon: tiles[c].$1, label: tiles[c].$2, value: tiles[c].$3),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.progress});
  final Achievement achievement;
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final done = progress.earned.contains(a.id);
    final value = a.value(progress).clamp(0, a.goal);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 10),
      decoration: BoxDecoration(
        color: done ? const Color(0xFF4A2868) : const Color(0xFF2E1846).withValues(alpha: .85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: done ? AppColors.gold : Colors.white24, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.gold.withValues(alpha: .25) : Colors.black26,
              border: Border.all(color: done ? AppColors.gold : Colors.white24, width: 2),
            ),
            child: done
                ? Text(a.emoji, style: const TextStyle(fontSize: 28))
                : ColorFiltered(
                    colorFilter: const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                    child: Opacity(opacity: .5, child: Text(a.emoji, style: const TextStyle(fontSize: 28))),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(a.title, style: AppText.button.copyWith(fontSize: 17, color: done ? AppColors.gold : AppColors.cream)),
                    ),
                    if (a.xp > 0)
                      Text(
                        '\u2066+${a.xp} XP\u2069',
                        style: AppText.small.copyWith(fontSize: 12, color: done ? AppColors.turquoise : Colors.white54),
                      ),
                  ],
                ),
                Text(a.goalText, style: AppText.small.copyWith(fontSize: 13, color: Colors.white70)),
                if (!done && a.goal > 1) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: a.progress(progress),
                            minHeight: 6,
                            backgroundColor: Colors.white12,
                            valueColor: const AlwaysStoppedAnimation(AppColors.turquoise),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$value / ${a.goal}', style: AppText.small.copyWith(fontSize: 12, color: Colors.white60)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (done) ...[const SizedBox(width: 6), const Icon(Icons.check_circle_rounded, color: AppColors.gold)],
        ],
      ),
    );
  }
}
