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
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../widgets/evidence_board.dart';
import '../widgets/rank_plate.dart';
import 'levels_screen.dart';
import 'achievements_screen.dart';
import 'play_screen.dart';
import '../daily/harbouq_daily.dart';
import '../engine/achievements.dart';
import '../friends/friends_screen.dart';

/// عالم حربوق: the player's level and XP, حربوق, and the eight games.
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
    _syncCases();
  }

  /// Cases solved before they counted here still count.
  Future<void> _syncCases() async {
    final cases = await ref.read(caseStoreProvider.future);
    final harbouq = await ref.read(harbouqStoreProvider.future);
    final solved = cases.progress.stars.values.where((s) => s > 0).length;
    final r = await harbouq.syncCases(solved);
    final settled = await settleOpenDaily(harbouq);
    if (settled || r.xp > 0 || r.achievements.isNotEmpty) ref.invalidate(harbouqStoreProvider);
  }

  Future<void> _open(HarbouqGame g) async {
    if (!ref.read(remoteProvider).isOn(g)) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _line = 'هذي اللعبة أعدّلها شوي… راجعة قريب! نجومك محفوظة';
        _mood = HarbouqMood.thinking;
      });
      return;
    }
    if (g == HarbouqGame.mystery) {
      await pushScreen(context, const CasesScreen());
      ref.invalidate(caseStoreProvider);
      return;
    }
    await pushScreen(context, HarbouqLevelsScreen(game: g));
  }

  /// Today's challenge, or, once played, حربوق reminding of tomorrow.
  Future<void> _daily(HarbouqProgress p) async {
    final day = today();
    if (p.dailyDoneOn(day)) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _line = 'خلصت تحدي اليوم: ${p.dailyMarks} (${p.dailyScore} نقطة). ارجع بكرة!';
        _mood = HarbouqMood.cheer;
      });
      return;
    }
    await pushScreen(context, HarbouqPlayScreen.daily(daily: day));
    ref.invalidate(harbouqStoreProvider);
  }

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final caseStars = ref.watch(caseStoreProvider).value?.progress.total ?? 0;
    final last = p.lastGame == null ? null : HarbouqGame.byId(p.lastGame!);
    // Where to go on, or where to begin.
    final next = [?last, if (last == null) ...HarbouqGame.values].where((g) => g != HarbouqGame.mystery && remote.isOn(g)).firstOrNull;
    final played = p.dailyDoneOn(today()), host = fitted(context, 150, 176);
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
                      child: PressScale(onTap: () => pushScreen(context, const HarbouqAchievementsScreen()), child: RankPlate(p)),
                    ),
                    const SizedBox(width: 6),
                    CountPlate('${p.totalStars + caseStars}'),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // What is below covers the end of him.
                    Transform.translate(
                      offset: Offset(0, next == null ? 0 : 14),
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
                          const ShowTitle('عالم حربوق', size: 54).animate().scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('ألغاز • تحقيق • ملاحظة • ذكاء', style: AppText.small.copyWith(color: AppColors.cream), maxLines: 1),
                          ),
                          const SizedBox(height: 8),
                          Talk(_line, maxWidth: 260),
                          const SizedBox(height: 6),
                        ],
                      ),
                    ),
                  ],
                ),
                if (next != null) ...[
                  const SizedBox(height: 6),
                  BigButton(
                    label: '${last == null ? 'ابدأ' : 'تابع'}: ${next.title}',
                    shine: true,
                    icon: Icons.play_arrow_rounded,
                    color: const Color(0xFF2FB45F),
                    height: 60,
                    art: next.asset,
                    onPressed: () => _open(next),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  spacing: 9,
                  children: [
                    if (remote.isOn(Part.harbouqDaily))
                      Expanded(
                        child: _Shortcut(
                          art: GameArt.daily,
                          title: 'تحدي اليوم',
                          sub: played ? (p.dailyStreak > 1 ? '${p.dailyStreak} أيام ورا بعض' : 'خلصته اليوم') : 'خمس أسئلة',
                          color: const Color(0xFFE0701C),
                          hot: !played,
                          done: played,
                          onTap: () => _daily(p),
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
                        onTap: () => pushScreen(context, const HarbouqFriendsScreen()),
                      ),
                    ),
                    Expanded(
                      child: _Shortcut(
                        art: GameArt.trophy,
                        title: 'إنجازاتي',
                        sub: '${p.earned.length} من ${achievements.length}',
                        color: const Color(0xFF3F63D8),
                        onTap: () => pushScreen(context, const HarbouqAchievementsScreen()),
                      ),
                    ),
                  ],
                ).animate(delay: 300.ms).fadeIn().slideY(begin: .2),
                const SizedBox(height: 14),
                EvidenceBoard(
                  title: 'اختر قضيتك',
                  count: HarbouqGame.values.length,
                  photo: (i) {
                    final g = HarbouqGame.values[i], stars = g == HarbouqGame.mystery ? caseStars : p.starsIn(g);
                    return PinnedPhoto(
                      picture: Image.asset(g.asset, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                      title: g.title,
                      turn: const [1.4, -1.6, -1.2, 1.5][i % 4],
                      stamp: remote.isOn(g) ? null : 'راجعة قريب',
                      onTap: () => _open(g),
                      below: stars > 0
                          ? Row(
                              spacing: 5,
                              children: [
                                const TokenRow.star(size: 19),
                                Text('$stars', style: AppText.big.copyWith(fontSize: 18, height: 1.2, color: AppColors.ink)),
                              ],
                            )
                          : Text(g.tagline, style: AppText.small.copyWith(fontSize: 14, color: const Color(0xFF7A5A3A))),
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
