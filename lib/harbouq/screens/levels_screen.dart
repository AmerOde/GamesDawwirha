import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/night_background.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import 'play_screen.dart';

/// A game's levels: stars and best score on each, locked until the one
/// before has a star.
class HarbouqLevelsScreen extends ConsumerStatefulWidget {
  const HarbouqLevelsScreen({super.key, required this.game});
  final HarbouqGame game;

  @override
  ConsumerState<HarbouqLevelsScreen> createState() => _HarbouqLevelsScreenState();
}

class _HarbouqLevelsScreenState extends ConsumerState<HarbouqLevelsScreen> {
  String? _line;

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final loaded = ref.watch(harbouqLevelsProvider(g));
    final levels = loaded.value ?? const [];
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(g.title, style: AppText.title.copyWith(fontSize: 32, color: AppColors.gold)),
                    ),
                    Text('⭐ ${p.starsIn(g)} / ${levels.length * 3}', style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset(g.asset, height: 130, width: double.infinity, fit: BoxFit.cover),
                ).animate().fadeIn().scale(begin: const Offset(.9, .9)),
                const SizedBox(height: 6),
                Text(g.tagline, style: AppText.small.copyWith(color: AppColors.cream)),
                const SizedBox(height: 10),
                Expanded(
                  child: loaded.hasError && levels.isEmpty
                      ? LoadFailed(back: false, onRetry: () => ref.invalidate(harbouqLevelsProvider(g)))
                      : ListView.separated(
                          itemCount: levels.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final level = levels[i];
                            final open = p.isOpen(g, level.id, before: i == 0 ? null : levels[i - 1].id);
                            final rec = p.record(g, level.id);
                            return _LevelTile(
                              number: level.number,
                              title: level.title,
                              stars: rec.stars,
                              best: rec.best,
                              open: open,
                              color: g.color,
                              onTap: () {
                                if (!open) {
                                  Sfx.instance.play(Sound.wrong);
                                  setState(() => _line = HarbouqLines.line(HarbouqEvent.locked));
                                  return;
                                }
                                pushScreen(context, HarbouqPlayScreen(game: g, level: level.id));
                              },
                            ).animate(delay: (100 * i).ms).fadeIn().slideX(begin: .2);
                          },
                        ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: SpeechBubble(text: _line ?? 'كل مرحلة أصعب من اللي قبلها… جاهز؟', maxWidth: 400)),
                    Harbouq(mood: _line == null ? HarbouqMood.investigate : HarbouqMood.thinking, size: 90),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.number,
    required this.title,
    required this.stars,
    required this.best,
    required this.open,
    required this.color,
    required this.onTap,
  });
  final int number;
  final String title;
  final int stars;
  final int best;
  final bool open;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: open ? 1 : .55,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2868), Color(0xFF2E1846)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: open ? AppColors.gold : Colors.white24, width: 2.5),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: open ? color : const Color(0xFF3A1F55),
                  border: Border.all(color: AppColors.gold, width: 2.5),
                ),
                child: open
                    ? Text('$number', style: AppText.big.copyWith(fontSize: 26, height: 1.2, color: AppColors.ink))
                    : const Icon(Icons.lock_rounded, color: AppColors.sand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
                    Text(best > 0 ? 'أفضل نتيجة: $best' : (open ? 'جاهزة' : 'تنفتح بنجمة في اللي قبلها'), style: AppText.small),
                  ],
                ),
              ),
              Row(
                children: [
                  for (var s = 0; s < 3; s++)
                    Opacity(
                      opacity: s < stars ? 1 : .25,
                      child: const Text('⭐', style: TextStyle(fontSize: 20)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
