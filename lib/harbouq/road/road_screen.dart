import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/scroll_shade.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../widgets/rank_plate.dart';
import '../widgets/trail.dart';
import 'notebook_screen.dart';
import 'road.dart';
import 'story_screen.dart';

/// The map of the road: a page for each chapter, with its stops on a path, and
/// the treasures of all of them above it.
class RoadScreen extends ConsumerStatefulWidget {
  const RoadScreen({super.key});

  @override
  ConsumerState<RoadScreen> createState() => _RoadScreenState();
}

class _RoadScreenState extends ConsumerState<RoadScreen> {
  PageController? _pages;
  int? _page;
  String? _line;

  /// Where the player was when this was last looked at: moving on to another
  /// chapter turns the page.
  int? _was;

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _turn(int to) {
    Sfx.instance.play(Sound.whoosh);
    _pages?.animateToPage(to, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);
  }

  Future<void> _play(Road road, HarbouqLevel stop, HarbouqProgress p) async {
    if (!road.isOpen(stop, p)) {
      Sfx.instance.play(Sound.wrong);
      setState(() => _line = HarbouqLines.line(HarbouqEvent.locked));
      return;
    }
    Sfx.instance.tap();
    await openStop(context, ref, road, stop);
    if (mounted) setState(() => _line = null);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(roadProvider), road = loaded.value;
    final p = ref.watch(harbouqStoreProvider).value?.progress;
    if (road == null || p == null) {
      return Scaffold(
        body: NightBackground(
          scene: GameScene.harbouq,
          veil: SceneVeil.strong,
          child: SafeArea(
            child: loaded.hasError
                ? LoadFailed(onRetry: () => ref.invalidate(roadProvider))
                : const Center(child: CircularProgressIndicator(color: AppColors.gold)),
          ),
        ),
      );
    }
    final next = road.next(p), at = next == null ? road.chapters.length - 1 : road.chapters.indexWhere((c) => c.id == next.chapter);
    _pages ??= PageController(initialPage: at);
    if (_was != null && _was != at) WidgetsBinding.instance.addPostFrameCallback((_) => _turn(at));
    _was = at;
    final page = _page ?? at, chapter = road.chapters[page], here = next?.chapter == chapter.id;
    return Scaffold(
      body: NightBackground(
        scene: chapter.scene,
        ahead: (_) => [
          for (final c in road.chapters.skip(page).take(2)) NightBackground.picture(c.scene),
          NightBackground.picture(GameScene.investigation),
          ...HarbouqMood.reactions,
        ],
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        children: [
                          Text(chapterName(chapter.number), style: AppText.small.copyWith(fontSize: 14.5, height: 1.1, color: AppColors.gold)),
                          ShowTitle(chapter.title, size: 34),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    CountPlate('${road.starsIn(chapter, p)}/${chapter.stops.length * 3}'),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _Treasures(road, p, page: page, onTap: _turn),
              const SizedBox(height: 4),
              Expanded(
                child: ScrollShade(
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: road.chapters.length,
                    onPageChanged: (i) => setState(() {
                      _page = i;
                      _line = null;
                    }),
                    itemBuilder: (_, i) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _path(road, road.chapters[i], p)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    HarbouqRow(
                      mood: _line != null ? HarbouqMood.thinking : (Road.isDone(chapter, p) ? HarbouqMood.cheer : HarbouqMood.investigate),
                      line: _line ?? _says(chapter, p, here: here),
                      size: 74,
                    ),
                    const SizedBox(height: 6),
                    if (here)
                      BigButton(
                        label: '${next!.id == road.stops.first.id ? 'ابدأ' : 'كمّل'}: ${next.title}',
                        shine: true,
                        icon: Icons.play_arrow_rounded,
                        color: const Color(0xFF2FB45F),
                        height: 60,
                        onPressed: () => _play(road, next, p),
                      )
                    else
                      BigButton(
                        label: next == null ? 'دفتر الملثّم' : 'ارجع لمحطتك',
                        icon: next == null ? Icons.menu_book_rounded : Icons.my_location_rounded,
                        color: const Color(0xFF6A3FC4),
                        height: 60,
                        onPressed: () => next == null ? pushScreen(context, const NotebookScreen()) : _turn(at),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _says(Chapter c, HarbouqProgress p, {required bool here}) {
    if (Road.isDone(c, p)) return '${c.lost} رجع${c.treasure.she ? 'ت' : ''} مكان${c.treasure.she ? 'ها' : 'ه'}! وتقدر ترجع تجمع كل النجوم';
    if (here) return 'مسروق: ${c.lost}. ورا الملثّم!';
    return 'هذا الفصل ينفتح لما ترجّع كنز اللي قبله';
  }

  Widget _path(Road road, Chapter c, HarbouqProgress p) {
    final done = Road.isDone(c, p);
    return Trail(
      color: const Color(0xFF6A3FC4),
      stops: [
        for (final stop in c.stops)
          () {
            final record = p.record(HarbouqGame.road, stop.id), open = road.isOpen(stop, p);
            return TrailStop(
              number: stop.number,
              title: stop.title,
              note: record.best > 0
                  ? 'رقمك: ${record.best}'
                  : stop.boss
                  ? 'نهاية الفصل'
                  : [
                      for (final g in {for (final item in stop.items) item.game}) g.title,
                    ].take(2).join(' • '),
              stars: record.stars,
              open: open,
              boss: stop.boss,
              chest: stop.chest > 0 && record.stars == 0,
              guard: !stop.boss ? null : (done ? c.treasure.asset : ThiefPose.idle.asset),
            );
          }(),
      ],
      onTap: (i) => _play(road, c.stops[i], p),
    );
  }
}

/// What was stolen in each chapter: those that are back shine, the others are
/// only shadows. A tap goes to the chapter.
class _Treasures extends StatelessWidget {
  const _Treasures(this.road, this.progress, {required this.page, required this.onTap});
  final Road road;
  final HarbouqProgress progress;
  final int page;
  final void Function(int page) onTap;

  static const _size = 46.0;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        spacing: 7,
        children: [
          for (final (i, c) in road.chapters.indexed)
            PressScale(
              onTap: () => onTap(i),
              child: Semantics(
                button: true,
                label: c.title,
                child: Transform.scale(
                  scale: i == page ? 1.14 : 1,
                  child: Medal(
                    size: _size,
                    look: i == page ? SlabLook.gold : SlabLook.violet,
                    core: Road.isDone(c, progress) ? RankPlate.core : SlabLook.night,
                    child: TreasurePicture(c, back: Road.isDone(c, progress), size: _size * .58),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The picture of what was stolen in a chapter. While it is gone there is only
/// its shape.
class TreasurePicture extends StatelessWidget {
  const TreasurePicture(this.chapter, {super.key, required this.back, required this.size});
  final Chapter chapter;
  final bool back;
  final double size;

  @override
  Widget build(BuildContext context) => Image(
    image: artFor(context, chapter.treasure.asset, high: size),
    width: size,
    height: size,
    fit: BoxFit.contain,
    color: back ? null : const Color(0xFF8E80B4),
    colorBlendMode: BlendMode.srcIn,
    filterQuality: FilterQuality.medium,
  );
}
