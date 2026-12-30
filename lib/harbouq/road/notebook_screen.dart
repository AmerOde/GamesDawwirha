import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/theme.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/woven_title.dart';
import '../engine/progress.dart';
import '../widgets/rank_plate.dart';
import 'road.dart';
import 'road_screen.dart';
import 'story_screen.dart';

/// دفتر الملثّم: the treasures that are back on their shelf, what is known
/// about the one who took them, and the story so far, to hear it again.
class NotebookScreen extends ConsumerWidget {
  const NotebookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(roadProvider), road = loaded.value;
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final bars = MediaQuery.paddingOf(context);
    final back = road?.chapters.where((c) => Road.isDone(c, p)).length ?? 0;
    return Scaffold(
      body: NightBackground(
        scene: GameScene.investigation,
        veil: SceneVeil.strong,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, bars.top + 8, 16, bars.bottom + 24),
          children: [
            Row(
              children: [
                GameIconButton.back(context),
                const Expanded(child: Center(child: ShowTitle('دفتر الملثّم', size: 38))),
                CountPlate('$back/${road?.chapters.length ?? 6}', sign: const SizedBox()),
              ],
            ),
            const SizedBox(height: 12),
            if (road == null)
              SizedBox(height: 320, child: loaded.hasError ? LoadFailed(back: false, onRetry: () => ref.invalidate(roadProvider)) : null)
            else ...[
              _Shelf(road, p).animate().fadeIn(duration: 250.ms).scale(begin: const Offset(.92, .92), curve: Curves.easeOutBack),
              const SizedBox(height: 18),
              const WovenTitle('اللي عرفناه عنه'),
              const SizedBox(height: 10),
              for (final (i, c) in road.chapters.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: ThiefNote(
                    number: c.number,
                    fact: Road.isDone(c, p) ? c.fact : null,
                  ).animate(delay: (80 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .1),
                ),
              if (p.told.any((id) => road.chapters.any((c) => id == c.openingId || id == c.endingId))) ...[
                const SizedBox(height: 10),
                const WovenTitle('القصة من أول'),
                const SizedBox(height: 10),
                for (final c in road.chapters)
                  for (final ending in const [false, true])
                    if (p.told.contains(ending ? c.endingId : c.openingId)) _Again(c, ending: ending),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// The treasures on their shelf: the places of those that are still gone are
/// empty but for a shadow.
class _Shelf extends StatelessWidget {
  const _Shelf(this.road, this.progress);
  final Road road;
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) => Slab(
    look: const SlabLook(light: Color(0xFF9A6234), face: Color(0xFF6E3F1B), side: Color(0xFF3A1D08)),
    radius: 24,
    rim: AppColors.gold,
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
    child: Column(
      spacing: 10,
      children: [
        for (var row = 0; row < road.chapters.length; row += 3)
          Column(
            children: [
              Row(
                children: [
                  for (final c in road.chapters.skip(row).take(3))
                    Expanded(
                      child: Column(
                        children: [
                          SizedBox(
                            height: 78,
                            child: Center(child: TreasurePicture(c, back: Road.isDone(c, progress), size: 72)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              // The board they stand on.
              const DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(5)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE2A765), Color(0xFF9A5F2A)]),
                  boxShadow: [BoxShadow(color: Color(0x73200E02), offset: Offset(0, 4))],
                ),
                child: SizedBox(height: 10, width: double.infinity),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  for (final c in road.chapters.skip(row).take(3))
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          c.lost,
                          style: AppText.small.copyWith(fontSize: 14, height: 1.3, color: Road.isDone(c, progress) ? AppColors.gold : const Color(0xFFD9BFA2)),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
      ],
    ),
  );
}

/// A part of the story, to be heard again.
class _Again extends StatelessWidget {
  const _Again(this.chapter, {required this.ending});
  final Chapter chapter;
  final bool ending;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: PressSlab(
      look: SlabLook.violet,
      radius: 17,
      depth: 5,
      onTap: () => pushScreen(context, StoryScreen(chapter: chapter, ending: ending)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Row(
        spacing: 10,
        children: [
          const Icon(Icons.play_circle_rounded, color: AppColors.gold, size: 28),
          Expanded(
            child: Text(
              '${chapterName(chapter.number)}: ${ending ? 'رجوع ${chapter.lost}' : chapter.title}',
              style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream),
            ),
          ),
        ],
      ),
    ),
  );
}
