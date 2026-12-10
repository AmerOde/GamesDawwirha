import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/night_background.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/scoring.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import 'play_screen.dart';
import '../../ads/ads.dart';
import '../daily/harbouq_daily.dart';
import '../friends/challenge_code.dart';
import '../friends/share_challenge.dart';
import '../../core/share_origin.dart';
import 'package:share_plus/share_plus.dart';

/// After a level: stars, score, time, accuracy, the XP earned, and where to go next.
class HarbouqResultScreen extends ConsumerStatefulWidget {
  const HarbouqResultScreen({
    super.key,
    required this.game,
    required this.level,
    required this.result,
    required this.reward,
    this.daily,
    this.challenge,
    this.duel,
  });
  final HarbouqGame game;
  final int level;
  final LevelResult result;
  final LevelReward reward;

  /// The day, after the daily challenge.
  final int? daily;

  /// The friend's challenge this level answered, and what the duel paid.
  final ChallengeCode? challenge;
  final LevelReward? duel;

  @override
  ConsumerState<HarbouqResultScreen> createState() => _HarbouqResultScreenState();
}

class _HarbouqResultScreenState extends ConsumerState<HarbouqResultScreen> {
  late final HarbouqEvent _event = switch (widget.result.stars) {
    3 => HarbouqEvent.levelPerfect,
    0 => HarbouqEvent.levelFailed,
    _ => HarbouqEvent.levelPassed,
  };
  late final _line = HarbouqLines.line(_event);

  /// What the rewarded ad added, once watched (null before).
  LevelReward? _doubled;

  bool get _plain => widget.daily == null && widget.challenge == null;

  @override
  void initState() {
    super.initState();
    Sfx.instance
      ..play(widget.result.passed ? Sound.win : Sound.wrong)
      ..heavy();
    if (_plain) Ads.instance.levelFinished();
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
    setState(() => _doubled = got);
  }

  Future<void> _shareDaily(int day) async {
    final origin = shareOrigin(context);
    final p = (await ref.read(harbouqStoreProvider.future)).progress;
    await SharePlus.instance.share(
      ShareParams(
        text: dailyShareText(day: day, marks: p.dailyMarks, score: p.dailyScore, streak: p.dailyStreak),
        sharePositionOrigin: origin,
      ),
    );
  }

  String get _time {
    final s = (widget.result.ms / 1000).round();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final levels = ref.watch(harbouqLevelsProvider(widget.game)).value;
    final daily = widget.daily;
    final challenge = widget.challenge;
    final plain = daily == null && challenge == null;
    final hasNext = plain && levels != null && widget.level + 1 < levels.length;
    final duel = widget.duel;
    final doubled = _doubled;
    final xp = widget.reward.xp + (duel?.xp ?? 0) + (doubled?.xp ?? 0);
    final levelUp = doubled?.levelUp ?? duel?.levelUp ?? widget.reward.levelUp;
    final unlocked = [...widget.reward.achievements, ...?duel?.achievements, ...?doubled?.achievements];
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
                    GameIconButton(
                      icon: Icons.home_rounded,
                      tooltip: 'عالم حربوق',
                      onPressed: () => _leave(() => Navigator.of(context).pop()),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        daily != null ? 'تحدي حربوق اليومي' : '${widget.game.title} • المرحلة ${widget.level + 1}',
                        style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        _Stars(stars: r.stars),
                        if (challenge != null) _Versus(mine: r.score, friend: challenge.name, theirs: challenge.score),
                        Text(
                          daily != null
                              ? 'خلصت تحدي اليوم!'
                              : r.stars == 3
                              ? 'مبروك! ما فاتك شي'
                              : r.passed
                              ? 'عديت المرحلة!'
                              : 'ما عدّيتها هالمرة',
                          style: AppText.title.copyWith(fontSize: 32, color: r.passed ? AppColors.gold : AppColors.cream),
                        ).animate(delay: 500.ms).fadeIn().scale(begin: const Offset(.7, .7)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(icon: '🎯', label: 'الدقة', value: '${(r.accuracy * 100).round()}٪'),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(icon: '⏱️', label: 'الوقت', value: _time),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(icon: '🏆', label: 'النقاط', value: '${r.score}'),
                            ),
                          ],
                        ).animate(delay: 700.ms).fadeIn().slideY(begin: .2),
                        const SizedBox(height: 10),
                        GoldPanel(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _Count(label: 'صح', value: r.correct, color: AppColors.turquoise),
                                  _Count(label: 'غلط', value: r.wrong, color: AppColors.coral),
                                  _Count(label: 'تلميحات', value: r.hints, color: AppColors.gold),
                                ],
                              ),
                              const Divider(color: Colors.white24, height: 20),
                              Text('مكافآتك', style: AppText.big.copyWith(fontSize: 20, color: AppColors.gold)),
                              const SizedBox(height: 6),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _Reward(text: '\u2066+$xp XP\u2069', color: AppColors.turquoise),
                                  if (widget.reward.newStars > 0) _Reward(text: '+${widget.reward.newStars} ⭐', color: AppColors.gold),
                                  if (plain && widget.reward.newBest && widget.reward.firstClear == false && r.passed)
                                    const _Reward(text: '🏅 أفضل نتيجة', color: AppColors.orange),
                                  if (levelUp != null) _Reward(text: '⬆️ مستواك صار $levelUp', color: const Color(0xFFB57CFF)),
                                  for (final a in unlocked) _Reward(text: '🏅 ${a.emoji} ${a.title}', color: const Color(0xFFE8A93C)),
                                  if (doubled != null) const _Reward(text: '\u2066📺 ×2\u2069', color: AppColors.turquoise),
                                ],
                              ),
                              // Offered only when an ad is loaded, so the button always works.
                              if (plain && doubled == null && widget.reward.baseXp > 0)
                                ValueListenableBuilder<bool>(
                                  valueListenable: Ads.instance.rewardedReady,
                                  builder: (context, ready, _) => !ready
                                      ? const SizedBox()
                                      : Padding(
                                          padding: const EdgeInsets.only(top: 10),
                                          child: TextButton.icon(
                                            onPressed: _double,
                                            style: TextButton.styleFrom(
                                              backgroundColor: AppColors.turquoise.withValues(alpha: .18),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(14),
                                                side: const BorderSide(color: AppColors.turquoise, width: 1.5),
                                              ),
                                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                            ),
                                            icon: const Text('📺', style: TextStyle(fontSize: 18)),
                                            label: Text(
                                              'شوف إعلان وضاعف خبرتك \u2066+${widget.reward.baseXp} XP\u2069',
                                              style: AppText.small.copyWith(color: AppColors.turquoise, fontWeight: FontWeight.w800),
                                            ),
                                          ),
                                        ),
                                ),
                            ],
                          ),
                        ).animate(delay: 900.ms).fadeIn().slideY(begin: .2),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: SpeechBubble(text: _line, maxWidth: 400)),
                            Harbouq(mood: HarbouqLines.mood(_event), size: 100),
                          ],
                        ).animate(delay: 1100.ms).fadeIn(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (daily != null) ...[
                  BigButton(
                    label: 'شارك نتيجتك',
                    icon: Icons.share_rounded,
                    color: const Color(0xFF3FBF6B),
                    onPressed: () => _shareDaily(daily),
                  ),
                  const SizedBox(height: 6),
                  Text('ارجع بكرة لتحدي جديد ☀️', style: AppText.small.copyWith(color: AppColors.cream)),
                  const SizedBox(height: 14),
                ],
                if (challenge != null) ...[
                  BigButton(
                    label: 'ردّ عليه بنتيجتك',
                    icon: Icons.reply_rounded,
                    color: AppColors.coral,
                    onPressed: () =>
                        shareChallenge(context, ref, game: widget.game, level: widget.level, score: r.score, answering: challenge),
                  ),
                  const SizedBox(height: 14),
                ],
                if (r.passed && hasNext)
                  BigButton(
                    label: 'المرحلة الجاية',
                    icon: Icons.fast_forward_rounded,
                    color: const Color(0xFF3FBF6B),
                    onPressed: () => _leave(() => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: widget.level + 1))),
                  ),
                const SizedBox(height: 8),
                if (plain)
                  Row(
                    children: [
                      Expanded(
                        child: BigButton(
                          label: 'إعادة',
                          icon: Icons.replay_rounded,
                          color: r.passed && hasNext ? const Color(0xFF5A3274) : AppColors.orange,
                          height: 56,
                          onPressed: () => _leave(() => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: widget.level))),
                        ),
                      ),
                      if (r.score > 0) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: BigButton(
                            label: 'تحدّى صاحبك',
                            icon: Icons.sports_kabaddi_rounded,
                            color: AppColors.coral,
                            height: 56,
                            onPressed: () => shareChallenge(context, ref, game: widget.game, level: widget.level, score: r.score),
                          ),
                        ),
                      ],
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

class _Stars extends StatelessWidget {
  const _Stars({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == 1 ? 18 : 0),
            child: ColorFiltered(
              // Stars not earned are dark silhouettes.
              colorFilter: ColorFilter.mode(i < stars ? Colors.transparent : const Color(0xCC1E1440), BlendMode.srcATop),
              child: Text('⭐', style: TextStyle(fontSize: i == 1 ? 70 : 54)),
            ).animate(delay: (250 + 250 * i).ms).scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 700.ms),
          ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: AppText.big.copyWith(fontSize: 26, color: color, height: 1.1)),
          Text(label, style: AppText.small),
        ],
      ),
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream),
      ),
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
    final verdict = mine > theirs
        ? 'غلبت \u2068$friend\u2069! 🏆'
        : mine < theirs
        ? '\u2068$friend\u2069 غلبك هالمرة 😅'
        : 'تعادل! 🤝';
    Widget side(String name, int score, bool winner) => Expanded(
      child: Column(
        children: [
          if (winner) const Text('👑', style: TextStyle(fontSize: 26)) else const SizedBox(height: 34),
          Text(
            name,
            style: AppText.button.copyWith(fontSize: 18, color: winner ? AppColors.gold : AppColors.cream),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text('$score', style: AppText.big.copyWith(fontSize: 30, color: winner ? AppColors.gold : AppColors.cream)),
        ],
      ),
    );
    return GoldPanel(
      child: Column(
        children: [
          Row(
            children: [
              side('أنت', mine, mine > theirs),
              Text('VS', style: AppText.logo.copyWith(fontSize: 34, color: AppColors.orange)),
              side(friend, theirs, theirs > mine),
            ],
          ),
          const SizedBox(height: 4),
          Text(verdict, style: AppText.big.copyWith(fontSize: 22, color: AppColors.turquoise)),
        ],
      ),
    ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(.8, .8));
  }
}
