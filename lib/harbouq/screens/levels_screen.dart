import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../widgets/rank_plate.dart';
import '../widgets/trail.dart';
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

  TrailStop _stop(HarbouqLevel level, bool open, LevelRecord rec) => TrailStop(
    number: level.number,
    title: level.title,
    note: rec.best > 0 ? 'أفضل نتيجة: ${rec.best}' : (open ? 'جاهزة' : 'تنفتح بنجمة في اللي قبلها'),
    stars: rec.stars,
    open: open,
  );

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
        ahead: (_) => [NightBackground.picture(GameScene.investigation), ...HarbouqMood.reactions],
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 10),
                    Expanded(child: Center(child: ShowTitle(g.title, size: 36))),
                    const SizedBox(width: 6),
                    CountPlate('${p.starsIn(g)}/${levels.length * 3}'),
                  ],
                ),
                const SizedBox(height: 10),
                _Cover(g).animate().fadeIn().scale(begin: const Offset(.9, .9), curve: Curves.easeOutBack),
                const SizedBox(height: 6),
                Expanded(
                  child: loaded.hasError && levels.isEmpty
                      ? LoadFailed(back: false, onRetry: () => ref.invalidate(harbouqLevelsProvider(g)))
                      : Trail(
                          color: g.color,
                          stops: [
                            for (final (i, level) in levels.indexed)
                              _stop(level, p.isOpen(g, level.id, before: i == 0 ? null : levels[i - 1].id), p.record(g, level.id)),
                          ],
                          onTap: (i) {
                            if (!p.isOpen(g, levels[i].id, before: i == 0 ? null : levels[i - 1].id)) {
                              Sfx.instance.play(Sound.wrong);
                              setState(() => _line = HarbouqLines.line(HarbouqEvent.locked));
                              return;
                            }
                            Sfx.instance.tap();
                            pushScreen(context, HarbouqPlayScreen(game: g, level: levels[i].id));
                          },
                        ),
                ),
                HarbouqRow(mood: _line == null ? HarbouqMood.investigate : HarbouqMood.thinking, line: _line ?? 'كل مرحلة أصعب من اللي قبلها… جاهز؟'),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The picture of the game in a golden frame, and what it is about.
class _Cover extends StatelessWidget {
  const _Cover(this.game);
  final HarbouqGame game;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.bottomCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ShowCard(
          color: game.color,
          band: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(ShowCard.radius - ShowCard.gold)),
            child: Image.asset(game.asset, fit: BoxFit.cover, width: double.infinity, filterQuality: FilterQuality.medium),
          ),
          high: fitted(context, 112, 142),
          fit: CardFit.hug,
          padding: EdgeInsets.zero,
        ),
      ),
      Slab(
        look: SlabLook.gold,
        radius: 14,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(game.tagline, style: AppText.big.copyWith(fontSize: 19, height: 1.45, color: AppColors.ink)),
      ),
    ],
  );
}
