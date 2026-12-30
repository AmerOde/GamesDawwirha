import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../ads/ads.dart';
import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/share.dart';
import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../game/titles.dart' show count;
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../../widgets/woven_title.dart';
import '../daily/harbouq_daily.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/ranks.dart';
import '../engine/scoring.dart';
import '../friends/challenge_code.dart';
import '../friends/share_challenge.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../road/road.dart';
import '../road/story_screen.dart';
import '../widgets/gift_picture.dart';
import '../widgets/landing_stars.dart';
import '../widgets/level_up.dart';
import '../widgets/loot.dart';
import '../widgets/rank_plate.dart';
import '../widgets/thing.dart';
import 'play_screen.dart';

/// After a stop, a run or the challenge of the day: stars, score, time, the XP
/// earned, and where to go next.
class HarbouqResultScreen extends ConsumerStatefulWidget {
  const HarbouqResultScreen({
    super.key,
    required this.game,
    required this.level,
    required this.result,
    required this.reward,
    required this.progress,
    this.aids = const {},
    this.daily,
    this.challenge,
    this.duel,
  });
  final HarbouqGame game;
  final HarbouqLevel level;
  final LevelResult result;
  final LevelReward reward;

  /// How far the player is with that.
  final HarbouqProgress progress;

  /// What the player's ranks made easier: it goes with a challenge to a friend.
  final Set<Perk> aids;

  /// The day, after the daily challenge.
  final int? daily;

  /// The friend's challenge this level answered, and what the duel paid.
  final ChallengeCode? challenge;
  final LevelReward? duel;

  @override
  ConsumerState<HarbouqResultScreen> createState() => _HarbouqResultScreenState();
}

class _HarbouqResultScreenState extends ConsumerState<HarbouqResultScreen> {
  late final HarbouqEvent _event = switch (widget.challenge) {
    ChallengeCode(:final score) when widget.result.score > score => HarbouqEvent.duelWon,
    ChallengeCode(:final score) when widget.result.score < score => HarbouqEvent.duelLost,
    ChallengeCode() => HarbouqEvent.duelTied,
    null when _run => widget.reward.newBest ? HarbouqEvent.runRecord : HarbouqEvent.runOver,
    null => switch (widget.result.stars) {
      3 => HarbouqEvent.levelPerfect,
      0 => HarbouqEvent.levelFailed,
      _ => HarbouqEvent.levelPassed,
    },
  };

  /// What came of a stop, or what he says to any game.
  late final _found = widget.result.passed ? widget.level.found : null;
  late final _line = _found ?? HarbouqLines.line(_event);

  /// What the rewarded ad added, once watched (null before).
  LevelReward? _doubled;
  late HarbouqProgress _progress = widget.progress;

  bool get _plain => widget.daily == null && widget.challenge == null;
  bool get _run => widget.result.run;

  final _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  final _timers = <Timer>[];

  /// The level reached, while its celebration covers the screen.
  int? _celebrating;

  @override
  void initState() {
    super.initState();
    final passed = widget.result.passed;
    // The stars land first (see LandingStars), then the verdict.
    _timers.add(
      Timer(_verdictAt, () {
        if (!mounted) return;
        Sfx.instance
          ..play(passed ? Sound.win : Sound.wrong)
          ..heavy();
        if (widget.result.stars == 3) _confetti.play();
      }),
    );
    if (_reached case final up?) _timers.add(Timer(_verdictAt + const Duration(milliseconds: 1300), () => _levelUp(up)));
    if (_plain) Ads.instance.levelFinished();
    Telemetry.event('harbouq_level_done', {
      'game': widget.game.id,
      if (widget.daily == null) 'level': _run ? HarbouqProgress.endless : widget.level.id,
      'stars': widget.result.stars,
      if (_run) 'solved': widget.result.correct,
      'kind': _plain ? 'plain' : (widget.daily != null ? 'daily' : 'challenge'),
    });
  }

  static const _verdictAt = Duration(milliseconds: 1250);

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _confetti.dispose();
    super.dispose();
  }

  void _levelUp(int level) {
    if (!mounted) return;
    Sfx.instance
      ..play(Sound.levelUp)
      ..heavy();
    setState(() => _celebrating = level);
    _timers.add(Timer(const Duration(milliseconds: 3200), () => _endLevelUp(level)));
  }

  void _endLevelUp(int level) {
    if (mounted && _celebrating == level) setState(() => _celebrating = null);
  }

  /// Leaving for the next screen: an ad may show first (see AdPolicy).
  Future<void> _leave(VoidCallback go) async {
    await Ads.instance.betweenGames();
    if (mounted) go();
  }

  /// The player chose to watch an ad to double this level's XP.
  Future<void> _double() async {
    if (!await Ads.instance.rewarded() || !mounted) return;
    final store = await ref.read(harbouqStoreProvider.future);
    final got = await store.bonus(widget.reward.baseXp);
    ref.invalidate(harbouqStoreProvider);
    if (!mounted) return;
    Sfx.instance.play(Sound.win);
    setState(() {
      _doubled = got;
      _progress = store.progress;
    });
    final up = got.levelUp;
    if (up != null) _timers.add(Timer(const Duration(milliseconds: 600), () => _levelUp(up)));
  }

  Future<void> _shareDaily(int day) async {
    final origin = shareOrigin(context);
    final p = (await ref.read(harbouqStoreProvider.future)).progress;
    await shareOut(
      'harbouq_daily',
      ShareParams(
        text: dailyShareText(day: day, marks: p.dailyMarks, score: p.dailyScore, streak: p.dailyStreak),
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result, daily = widget.daily, challenge = widget.challenge;
    final stop = widget.game == HarbouqGame.road, road = stop ? ref.watch(roadProvider).value : null;
    final next = _plain && r.passed ? road?.after(widget.level.id) : null;
    // The end of a chapter that has not been told yet comes first.
    final chapter = road?.chapterOf(widget.level), ending = widget.level.boss && r.passed && chapter != null && !_progress.told.contains(chapter.endingId);
    return MusicSpot(
      MusicLevel.low,
      // After the stars, and the new level if there is one.
      after: Duration(seconds: _reached == null ? 3 : 6),
      child: Scaffold(
        body: NightBackground(
          scene: GameScene.harbouq,
          veil: SceneVeil.strong,
          child: Stack(
            children: [
              if (r.passed)
                Positioned(
                  top: MediaQuery.paddingOf(context).top - 90,
                  left: -40,
                  right: -40,
                  height: 430,
                  child: const FittedBox(child: SunRays(size: 430, rays: 16)).animate(delay: 350.ms).fadeIn(duration: 600.ms),
                ),
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: _side),
                      child: Row(
                        children: [
                          GameIconButton(icon: Icons.home_rounded, tooltip: 'عالم حربوق', onPressed: () => _leave(() => Navigator.of(context).pop())),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ShowTitle(daily != null ? 'تحدي حربوق اليومي' : (stop ? widget.level.title : widget.game.title), size: 28),
                                if (daily == null)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(start: 3),
                                    child: Text(
                                      chapter == null ? 'رقمك: ${_progress.runOf(widget.game).most}' : '${chapter.title} • المحطة ${widget.level.number}',
                                      style: AppText.small,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, room) => SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: _side),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: room.maxHeight),
                            child: Center(
                              child: Squeeze(high: room.maxHeight, least: .82, child: _story()),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(_side, 6, _side, 12),
                      child: Column(
                        spacing: 10,
                        children: [
                          if (daily != null) ...[
                            BigButton(label: 'شارك نتيجتك', icon: Icons.share_rounded, color: const Color(0xFF3FBF6B), onPressed: () => _shareDaily(daily)),
                            Text('ارجع بكرة لتحدي جديد ☀️', style: AppText.small.copyWith(color: AppColors.cream)),
                          ],
                          if (challenge != null)
                            BigButton(
                              label: 'ردّ عليه بنتيجتك',
                              icon: Icons.reply_rounded,
                              color: AppColors.coral,
                              onPressed: () => _challenge(answering: challenge),
                            ),
                          if (ending)
                            BigButton(
                              label: chapter.accused.isEmpty ? 'رجّع الكنز!' : 'اكشف اللثام!',
                              height: 66,
                              art: chapter.treasure.asset,
                              color: const Color(0xFF3FBF6B),
                              shine: true,
                              // It goes on from there: nothing comes in between.
                              onPressed: () => replaceScreen(context, endingOf(road!, chapter)),
                            )
                          else if (next != null)
                            BigButton(
                              label: next.number == 1 ? 'الفصل الجاي' : 'المحطة الجاية',
                              height: 66,
                              icon: Icons.fast_forward_rounded,
                              color: const Color(0xFF3FBF6B),
                              shine: true,
                              onPressed: () => _leave(() => openStop(context, ref, road!, next, replace: true)),
                            ),
                          if (_plain)
                            Row(
                              spacing: 10,
                              children: [
                                Expanded(
                                  child: BigButton(
                                    label: _run ? 'جولة ثانية' : 'إعادة',
                                    icon: Icons.replay_rounded,
                                    color: next != null || ending ? const Color(0xFF6A3FC4) : AppColors.orange,
                                    height: 56,
                                    onPressed: () => _leave(
                                      () => replaceScreen(context, stop ? HarbouqPlayScreen.road(widget.level.id) : HarbouqPlayScreen.run(widget.game)),
                                    ),
                                  ),
                                ),
                                if (r.score > 0)
                                  Expanded(
                                    child: BigButton(
                                      label: 'تحدّى صاحبك',
                                      icon: Icons.sports_kabaddi_rounded,
                                      color: AppColors.coral,
                                      height: 56,
                                      onPressed: _challenge,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: const Alignment(0, -.75),
                child: ConfettiWidget(
                  confettiController: _confetti,
                  blastDirectionality: BlastDirectionality.explosive,
                  numberOfParticles: 36,
                  maxBlastForce: 40,
                  minBlastForce: 14,
                  gravity: .22,
                  colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream],
                ),
              ),
              if (_celebrating case final level?)
                Positioned.fill(
                  child: LevelUp(key: ValueKey(level), level: level, gifts: [for (final g in _got) ...g.gifts], onTap: () => _endLevelUp(level)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static const _side = 16.0;

  Future<void> _challenge({ChallengeCode? answering}) => shareChallenge(
    context,
    ref,
    game: widget.game,
    level: widget.level,
    score: widget.result.score,
    solved: _run ? widget.result.correct : null,
    aids: answering?.aids ?? widget.aids,
    answering: answering,
  );

  /// All that came of it, one after the other.
  List<LevelReward> get _got => [widget.reward, ?widget.duel, ?_doubled];

  /// The level reached by all of this, if there is a new one.
  int? get _reached => _doubled?.levelUp ?? widget.duel?.levelUp ?? widget.reward.levelUp;

  /// What came of it: the stars on the card with the numbers and the rewards,
  /// how far the player's own level is now, and what حربوق has to say.
  Widget _story() {
    final r = widget.result, challenge = widget.challenge;
    final got = _got, xp = got.fold(0, (sum, g) => sum + g.xp);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.topCenter,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: LandingStars.high - 38),
              child: ShowCard(
                color: r.passed ? const Color(0xFF7A45D8) : const Color(0xFF574A7C),
                fit: CardFit.hug,
                high: 80,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                band: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 32, 12, 2),
                  child: Center(
                    child: ShowTitle.cream(
                      widget.daily != null
                          ? 'خلصت تحدي اليوم!'
                          : _run
                          ? (widget.reward.newBest ? 'رقم قياسي!' : (r.correct == 0 ? 'ولا لغز هالمرة' : 'حليت ${count(r.correct, 'لغز', 'لغزين', 'ألغاز')}'))
                          : r.stars == 3
                          ? 'مبروك! ما فاتك شي'
                          : r.passed
                          ? (widget.reward.treasure ? 'مسكنا أثره!' : 'عديت المحطة!')
                          : 'ما عدّيتها هالمرة',
                      size: 33,
                    ).animate(delay: _verdictAt).fadeIn(duration: 150.ms).scale(begin: const Offset(1.8, 1.8), curve: Curves.easeOutBack, duration: 450.ms),
                  ),
                ),
                child: Column(
                  spacing: 7,
                  children: [
                    if (challenge != null) _Versus(mine: r.score, friend: challenge.name, theirs: challenge.score),
                    _Facts(result: r, run: _run).animate(delay: 1400.ms).fadeIn().slideY(begin: .15),
                    // Where there are two to be compared, there is enough on it.
                    if (challenge == null) const WovenTitle.onPaper('مكافآتك'),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (i, loot) in _loot(xp, got).indexed)
                          loot
                              .animate(delay: (1600 + 130 * i).ms)
                              .fadeIn(duration: 100.ms)
                              .scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack, duration: 380.ms),
                      ],
                    ),
                    // Offered only when an ad is loaded, so the button always works.
                    if (_plain && _doubled == null && widget.reward.baseXp > 0)
                      ValueListenableBuilder<bool>(
                        valueListenable: Ads.instance.rewardedReady,
                        builder: (context, ready, _) => !ready
                            ? const SizedBox()
                            : PressSlab(
                                look: SlabLook.right,
                                radius: 16,
                                depth: 5,
                                onTap: _double,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                child: FittedBox(
                                  child: Row(
                                    spacing: 7,
                                    children: [
                                      const Icon(Icons.smart_display_rounded, color: Colors.white, size: 24),
                                      Text(
                                        'شوف إعلان وضاعف خبرتك \u2066+${widget.reward.baseXp} XP\u2069',
                                        style: AppText.button.copyWith(fontSize: 16.5, color: Colors.white),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                  ],
                ),
              ),
            ).animate().fadeIn(duration: 160.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 350.ms),
            LandingStars(r.stars),
          ],
        ),
        const SizedBox(height: 9),
        RankPlate(_progress, gained: xp, high: 46).animate(delay: 1750.ms).fadeIn().slideY(begin: .2),
        const SizedBox(height: 4),
        HarbouqRow(mood: _found == null ? HarbouqLines.mood(_event) : HarbouqMood.idea, line: _line, size: 88, delay: 1950.ms).animate(delay: 1900.ms).fadeIn(),
      ],
    );
  }

  /// The lenses that came with the ranks: they are shown with those.
  static int _ofGifts(LevelReward r) => r.gifts.fold(0, (sum, g) => sum + g.lenses);

  List<Widget> _loot(int xp, List<LevelReward> got) {
    final reward = widget.reward;
    return [
      Loot(art: GameArt.lightning, text: '\u2066+$xp XP\u2069'),
      if (reward.times > 1) Loot(art: GameArt.gift, text: 'الخبرة ×${reward.times}'),
      if (reward.newStars > 0) Loot(head: const TokenRow.star(size: 25), text: '\u2066+${reward.newStars}\u2069'),
      if (reward.chest > 0) Loot(look: SlabLook.gold, art: GameArt.chest, text: '${reward.chest} عدسات من الصندوق'),
      if (reward.lenses - reward.chest - _ofGifts(reward) case final more when more > 0)
        Loot(art: GameArt.magnifier, text: '\u2066+$more\u2069 ${more >= 3 && more <= 10 ? 'عدسات' : 'عدسة'}'),
      if (_plain && reward.newBest && !reward.firstClear && widget.result.passed) Loot(art: GameArt.medal(1), text: 'أفضل نتيجة'),
      if (_reached case final level?)
        Loot(
          head: Medal.text('$level', size: 30, core: RankPlate.core),
          text: 'مستوى جديد',
        ),
      for (final gift in [for (final g in got) ...g.gifts]) Loot(head: GiftPicture(gift, size: 30), text: gift.title),
      for (final a in [for (final g in got) ...g.achievements]) Loot(look: SlabLook.gold, head: Thing(a.emoji, size: 25), text: a.title),
      if (_doubled != null)
        const Loot(
          look: SlabLook.right,
          head: Icon(Icons.smart_display_rounded, color: Colors.white, size: 24),
          text: '×2',
        ),
    ];
  }
}

/// The numbers of the level: the three that matter big, with their pictures,
/// and under them what they come from.
class _Facts extends StatelessWidget {
  const _Facts({required this.result, this.run = false});
  final LevelResult result;

  /// Without an end: how many were solved is what counts.
  final bool run;

  String get _time {
    final s = (result.ms / 1000).round();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    Widget fact(String art, String label, String value) => Expanded(
      child: Column(
        children: [
          ArtImage(art, height: 35),
          Text(value, style: AppText.big.copyWith(fontSize: 27, height: 1.2, color: AppColors.ink)),
          Text(label, style: AppText.small.copyWith(fontSize: 14, height: 1.2, color: WovenTitle.ink)),
        ],
      ),
    );
    Widget count(Widget sign, int n, String what) => Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 5,
          children: [
            sign,
            Text('$n $what', style: AppText.button.copyWith(fontSize: 15.5, color: AppColors.ink)),
          ],
        ),
      ),
    );
    const line = SizedBox(width: 1.5, height: 62, child: ColoredBox(color: Color(0x33A35A08)));
    return Column(
      spacing: 7,
      children: [
        Row(
          children: [
            run ? fact(GameArt.brain, 'ألغاز محلولة', '${result.correct}') : fact(GameArt.magnifier, 'الدقة', '${(result.accuracy * 100).round()}%'),
            line,
            fact(GameArt.hourglass, 'الوقت', _time),
            line,
            fact(GameArt.bigTrophy, 'النقاط', '${result.score}'),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(color: const Color(0x1FA35A08), borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                count(Medal.icon(Icons.check_rounded, size: 23, look: SlabLook.right), result.correct, 'صح'),
                count(Medal.icon(Icons.close_rounded, size: 23, look: SlabLook.wrong), result.wrong, 'غلط'),
                count(const ArtImage(GameArt.magnifier, height: 24), result.hints, 'عدسات'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// You against the friend whose challenge this was.
class _Versus extends StatelessWidget {
  const _Versus({required this.mine, required this.friend, required this.theirs});
  final int mine;
  final String friend;
  final int theirs;

  @override
  Widget build(BuildContext context) {
    Widget side(String name, int score, bool winner) => Expanded(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Slab(
            look: winner ? SlabLook.gold : SlabLook.violet,
            radius: 17,
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 1),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(name, style: AppText.button.copyWith(fontSize: 18, height: 1.2, color: winner ? AppColors.ink : AppColors.cream)),
                  ),
                  Text('$score', style: AppText.big.copyWith(fontSize: 31, height: 1.2, color: winner ? AppColors.ink : AppColors.gold)),
                ],
              ),
            ),
          ),
          if (winner) Positioned(top: -20, child: const ArtImage(GameArt.crown, height: 32)),
        ],
      ),
    );
    return Column(
      children: [
        const SizedBox(height: 10),
        Row(
          children: [
            side('أنت', mine, mine > theirs),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: const ArtImage(GameArt.duel, height: 46)),
            side(friend, theirs, theirs > mine),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          mine > theirs
              ? 'غلبت \u2068$friend\u2069!'
              : mine < theirs
              ? '\u2068$friend\u2069 غلبك هالمرة'
              : 'تعادل!',
          style: AppText.big.copyWith(fontSize: 23, height: 1.25, color: mine < theirs ? SlabLook.wrong.face : SlabLook.right.side),
        ),
      ],
    ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(.8, .8));
  }
}
