import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cases/case_file.dart';
import '../../cases/cases_screen.dart';
import '../../core/nav.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show Talk;
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../daily/harbouq_daily.dart';
import '../engine/progress.dart';
import '../friends/friends_screen.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../road/notebook_screen.dart';
import '../road/road.dart';
import '../road/road_screen.dart';
import '../road/story_screen.dart';
import '../widgets/evidence_board.dart';
import '../widgets/rank_plate.dart';
import 'achievements_screen.dart';
import 'play_screen.dart';

/// عالم حربوق: how far the player is, the road after the masked one, the
/// challenges without an end, and every game by itself.
class HarbouqWorldScreen extends ConsumerStatefulWidget {
  const HarbouqWorldScreen({super.key});

  @override
  ConsumerState<HarbouqWorldScreen> createState() => _HarbouqWorldScreenState();
}

class _HarbouqWorldScreenState extends ConsumerState<HarbouqWorldScreen> {
  late String _line = switch (ref.read(remoteProvider).event) {
    RemoteEvent(:final emoji, :final xpTimes) when xpTimes > 1 => 'الخبرة ×$xpTimes هالأيام $emoji… لا تفوّتها!',
    _ => HarbouqLines.line(HarbouqEvent.greeting),
  };
  HarbouqMood _mood = HarbouqMood.normal;

  @override
  void initState() {
    super.initState();
    _arrive();
  }

  /// Cases solved before they counted here still count, a daily that was left
  /// open is closed, and on a new day there are lenses again.
  Future<void> _arrive() async {
    final cases = await ref.read(caseStoreProvider.future);
    final harbouq = await ref.read(harbouqStoreProvider.future);
    final solved = cases.progress.stars.values.where((s) => s > 0).length;
    await harbouq.syncCases(solved);
    await settleOpenDaily(harbouq);
    await harbouq.update((p) => p.onDay(today()));
    if (mounted) ref.invalidate(harbouqStoreProvider);
  }

  void _say(String line, HarbouqMood mood) {
    Sfx.instance.play(Sound.pop);
    setState(() {
      _line = line;
      _mood = mood;
    });
  }

  /// Whether [g] can be opened. If not, حربوق says so.
  bool _isOn(HarbouqGame g) {
    if (ref.read(remoteProvider).isOn(g)) return true;
    _say('هذي أعدّلها شوي… راجعة قريب! نجومك محفوظة', HarbouqMood.thinking);
    return false;
  }

  Future<void> _go(Widget screen) async {
    await pushScreen(context, screen);
    ref.invalidate(harbouqStoreProvider);
  }

  Future<void> _open(HarbouqGame g) async {
    if (!_isOn(g)) return;
    if (g != HarbouqGame.mystery) return _go(HarbouqPlayScreen.run(g));
    await pushScreen(context, const CasesScreen());
    ref.invalidate(caseStoreProvider);
  }

  /// On along the road, straight to the next stop.
  Future<void> _goOn(Road road, HarbouqProgress p) async {
    if (!_isOn(HarbouqGame.road)) return;
    final next = road.next(p);
    if (next == null) return _go(const RoadScreen());
    await openStop(context, ref, road, next);
  }

  /// Today's challenge, or, once played, حربوق reminding of tomorrow.
  Future<void> _daily(HarbouqProgress p) async {
    final day = today();
    if (p.dailyDoneOn(day)) return _say('خلصت تحدي اليوم: ${p.dailyMarks} (${p.dailyScore} نقطة). ارجع بكرة!', HarbouqMood.cheer);
    await _go(HarbouqPlayScreen.daily(daily: day));
  }

  /// What hangs on the board: every game by itself, the case files, and the
  /// notebook.
  static const _photos = [...HarbouqGame.puzzles, HarbouqGame.mystery];

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final caseStars = ref.watch(caseStoreProvider).value?.progress.total ?? 0;
    final loaded = ref.watch(roadProvider), road = loaded.value;
    final played = p.dailyDoneOn(today()), host = fitted(context, 132, 160), run = p.runOf(HarbouqGame.genius).most;
    // It scrolls on behind the bars of the phone.
    final bars = MediaQuery.paddingOf(context);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        ahead: (_) => [
          for (final mood in const [HarbouqMood.investigate, HarbouqMood.thinking, HarbouqMood.cheer]) smallArtOf(mood.asset),
        ],
        child: SafeArea(
          top: false,
          bottom: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(12, bars.top + 8, 12, bars.bottom + 24),
            child: Column(
              children: [
                Row(
                  children: [
                    GameIconButton.back(context),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PressScale(onTap: () => _go(const HarbouqAchievementsScreen()), child: RankPlate(p)),
                    ),
                    const SizedBox(width: 6),
                    CountPlate('${p.lenses}', sign: const ArtImage(GameArt.magnifier, height: 27)),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // What is below covers the end of him.
                    Transform.translate(
                      offset: const Offset(0, 12),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // The light of the lanterns, so that he stands out.
                          Positioned.fill(
                            child: OverflowBox(
                              maxWidth: host * 1.75,
                              maxHeight: host * 1.75,
                              child: const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(colors: [Color(0xD9FFC04A), Color(0x73FF9A2E), Color(0x00FF9A2E)], stops: [.1, .55, 1]),
                                ),
                                child: SizedBox.expand(),
                              ),
                            ),
                          ),
                          Harbouq(mood: _mood, size: host).animate().slideX(begin: .4, curve: Curves.easeOutBack, duration: 600.ms),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          const ShowTitle('عالم حربوق', size: 50).animate().scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
                          const SizedBox(height: 6),
                          Talk(_line, maxWidth: 260),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (road != null)
                  _RoadCard(
                    road,
                    p,
                    onMap: () => _isOn(HarbouqGame.road) ? _go(const RoadScreen()) : null,
                    onGo: () => _goOn(road, p),
                  ).animate().fadeIn(duration: 220.ms).slideY(begin: .08, curve: Curves.easeOutBack)
                else if (loaded.hasError)
                  SizedBox(height: 260, child: LoadFailed(back: false, onRetry: () => ref.invalidate(roadProvider))),
                const SizedBox(height: 10),
                Row(
                  spacing: 9,
                  children: [
                    if (remote.isOn(Part.harbouqDaily))
                      Expanded(
                        child: _Shortcut(
                          art: GameArt.daily,
                          title: 'تحدي اليوم',
                          sub: played ? (p.dailyStreak > 1 ? '${p.dailyStreak} أيام ورا بعض' : 'خلصته اليوم') : 'خمس ألغاز',
                          color: const Color(0xFFE0701C),
                          hot: !played,
                          done: played,
                          onTap: () => _daily(p),
                        ),
                      ),
                    Expanded(
                      child: _Shortcut(
                        art: GameArt.bigCrown,
                        title: 'تحدي الداهية',
                        sub: run == 0 ? 'كم لغز تصمد؟' : 'رقمك $run',
                        color: const Color(0xFF3F63D8),
                        onTap: () => _open(HarbouqGame.genius),
                      ),
                    ),
                    Expanded(
                      child: _Shortcut(
                        art: GameArt.duel,
                        title: 'الأصدقاء',
                        sub: p.friends.isEmpty
                            ? 'تحدّاهم'
                            : p.friends.length == 1
                            ? 'صاحب واحد'
                            : p.friends.length == 2
                            ? 'صاحبين'
                            : '${p.friends.length} أصحاب',
                        color: const Color(0xFFC4314F),
                        onTap: () => _go(const HarbouqFriendsScreen()),
                      ),
                    ),
                  ],
                ).animate(delay: 200.ms).fadeIn().slideY(begin: .2),
                const SizedBox(height: 14),
                EvidenceBoard(
                  title: 'ساحة التدريب',
                  count: _photos.length + 1,
                  photo: (i) {
                    final turn = const [1.4, -1.6, -1.2, 1.5][i % 4], ink = AppText.small.copyWith(fontSize: 14, color: const Color(0xFF7A5A3A));
                    if (i == _photos.length) {
                      return PinnedPhoto(
                        picture: const _Notebook(),
                        title: 'دفتر الملثّم',
                        turn: turn,
                        onTap: () => _go(const NotebookScreen()),
                        below: Text('الكنوز والأدلة والقصة', style: ink),
                      );
                    }
                    final g = _photos[i], best = p.runOf(g).most, stars = g == HarbouqGame.mystery ? caseStars : 0;
                    return PinnedPhoto(
                      picture: Image.asset(g.asset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                      title: g.title,
                      turn: turn,
                      stamp: remote.isOn(g) ? null : 'راجعة قريب',
                      onTap: () => _open(g),
                      below: best > 0 || stars > 0
                          ? Row(
                              spacing: 5,
                              children: [
                                stars > 0 ? const TokenRow.star(size: 19) : const ArtImage(GameArt.trophy, height: 19),
                                Text(stars > 0 ? '$stars' : 'رقمك $best', style: AppText.big.copyWith(fontSize: 17, height: 1.2, color: AppColors.ink)),
                              ],
                            )
                          : Text(g.tagline, style: ink),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where the player is on the road: the place of the chapter with the masked
/// one in it, how much of it is done, and the way on.
class _RoadCard extends StatelessWidget {
  const _RoadCard(this.road, this.progress, {required this.onMap, required this.onGo});
  final Road road;
  final HarbouqProgress progress;
  final VoidCallback onMap, onGo;

  @override
  Widget build(BuildContext context) {
    final next = road.next(progress), chapter = next == null ? road.chapters.last : road.chapterOf(next);
    final done = chapter.stops.where((s) => progress.record(HarbouqGame.road, s.id).stars > 0).length, all = chapter.stops.length;
    final fresh = next != null && road.stops.first.id == next.id, high = fitted(context, 128, 156);
    return ShowCard(
      color: const Color(0xFF7A45D8),
      fit: CardFit.hug,
      high: high,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      band: GestureDetector(
        onTap: onMap,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(ShowCard.radius - ShowCard.gold)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image(image: NightBackground.picture(chapter.scene), fit: BoxFit.cover, alignment: const Alignment(0, .25), filterQuality: FilterQuality.medium),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [Color(0xD91C0F3A), Color(0x801C0F3A), Color(0x1A1C0F3A)],
                    stops: [0, .5, 1],
                  ),
                ),
              ),
              Positioned(
                left: 4,
                bottom: -high * .06,
                child: ArtImage(
                  (next == null ? ThiefPose.caught : (done == 0 ? ThiefPose.grab : ThiefPose.run)).asset,
                  height: high * .98,
                ).animate().slideX(begin: -.5, curve: Curves.easeOutCubic, duration: 700.ms).fadeIn(duration: 200.ms),
              ),
              PositionedDirectional(
                start: 16,
                top: 10,
                bottom: 8,
                width: 200,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(chapterName(chapter.number), style: AppText.big.copyWith(fontSize: 18, height: 1.2, color: AppColors.gold)),
                    ShowTitle.cream(chapter.title, size: 32),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        next == null ? 'رجعت كل الكنوز!' : 'مسروق: ${chapter.lost}',
                        style: AppText.small.copyWith(fontSize: 15.5, height: 1.4, color: AppColors.cream),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      child: Column(
        spacing: 9,
        children: [
          Row(
            spacing: 10,
            children: [
              Expanded(child: FillBar(done / all, color: SlabLook.right.face, high: 15)),
              Text(
                '$done/$all',
                textDirection: TextDirection.ltr,
                style: AppText.big.copyWith(fontSize: 18, height: 1.2, color: AppColors.ink),
              ),
              PressSlab(
                look: SlabLook.violet,
                radius: 13,
                depth: 4,
                onTap: onMap,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    const Icon(Icons.map_rounded, size: 19, color: AppColors.gold),
                    Text('الخريطة', style: AppText.button.copyWith(fontSize: 15.5, color: AppColors.cream)),
                  ],
                ),
              ),
            ],
          ),
          BigButton(
            label: next == null ? 'ارجع اجمع كل النجوم' : (fresh ? 'ابدأ الرحلة' : 'كمّل: ${next.title}'),
            shine: true,
            icon: Icons.play_arrow_rounded,
            color: const Color(0xFF2FB45F),
            height: 58,
            onPressed: onGo,
          ),
        ],
      ),
    );
  }
}

/// The picture of the notebook: the masked one among question marks.
class _Notebook extends StatelessWidget {
  const _Notebook();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: RadialGradient(radius: .9, colors: [Color(0xFF9A63F2), Color(0xFF2A1458)])),
    child: Stack(
      alignment: Alignment.bottomCenter,
      children: [
        for (final (x, y, size) in const [(-.82, -.5, 34.0), (.8, -.7, 42.0), (.66, .25, 26.0), (-.62, .5, 24.0)])
          Align(
            alignment: Alignment(x, y),
            child: Text(
              '؟',
              style: AppText.big.copyWith(fontSize: size, height: 1, color: const Color(0x99FFD75E)),
            ),
          ),
        Padding(padding: const EdgeInsets.only(top: 6), child: ArtImage(ThiefPose.idle.asset, height: 190)),
      ],
    ),
  );
}

/// One of the three ways on under حربوق: its picture leans out over it.
class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.art, required this.title, required this.sub, required this.color, required this.onTap, this.hot = false, this.done = false});
  final String art, title, sub;
  final Color color;
  final VoidCallback onTap;

  /// Something new is waiting there.
  final bool hot;

  /// Nothing more to do there today.
  final bool done;

  static const _art = 66.0;

  @override
  Widget build(BuildContext context) {
    final tile = SizedBox(
      height: 112,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: 20,
            child: PressSlab(
              look: SlabLook.of(color, text: Colors.white),
              radius: 22,
              onTap: onTap,
              padding: const EdgeInsets.fromLTRB(6, _art - 22, 6, 2),
              child: Column(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(title, style: AppText.big.copyWith(fontSize: 19, height: 1.2, color: Colors.white)),
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(sub, style: AppText.small.copyWith(fontSize: 13, height: 1.2, color: const Color(0xFFFFEFC9))),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _art,
            child: IgnorePointer(child: ArtImage(art, height: _art)),
          ),
          if (hot || done)
            PositionedDirectional(
              top: 13,
              end: -3,
              child: IgnorePointer(
                child: done
                    ? Medal.icon(Icons.check_rounded, size: 28, look: SlabLook.right)
                    : Slab(
                        look: SlabLook.gold,
                        radius: 11,
                        depth: 2,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: Text('جديد!', style: AppText.big.copyWith(fontSize: 14, height: 1.4, color: AppColors.ink)),
                      ),
              ),
            ),
        ],
      ),
    );
    return hot ? tile.restless((a) => a.scaleXY(begin: 1, end: 1.035, duration: 800.ms, curve: Curves.easeInOut)) : tile;
  }
}
