import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/telemetry.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/juice.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../engine/achievements.dart' show titleFor;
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
import '../../core/share.dart';
import '../../widgets/game_icon.dart';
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
  final HarbouqLevel level;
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

  final _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
  final _timers = <Timer>[];

  /// The level reached, while its celebration covers the screen.
  int? _celebrating;

  @override
  void initState() {
    super.initState();
    final passed = widget.result.passed;
    // The stars land first (see _Stars), then the verdict.
    _timers.add(
      Timer(_verdictAt, () {
        if (!mounted) return;
        Sfx.instance
          ..play(passed ? Sound.win : Sound.wrong)
          ..heavy();
        if (widget.result.stars == 3) _confetti.play();
      }),
    );
    final up = widget.duel?.levelUp ?? widget.reward.levelUp;
    if (up != null) _timers.add(Timer(_verdictAt + const Duration(milliseconds: 1300), () => _levelUp(up)));
    if (_plain) Ads.instance.levelFinished();
    Telemetry.event('harbouq_level_done', {
      'game': widget.game.id,
      if (widget.daily == null) 'level': widget.level.id,
      'stars': widget.result.stars,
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
    setState(() => _doubled = got);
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
    final next = plain && r.passed ? levels?.after(widget.level.id) : null;
    final duel = widget.duel;
    final doubled = _doubled;
    final xp = widget.reward.xp + (duel?.xp ?? 0) + (doubled?.xp ?? 0);
    final levelUp = doubled?.levelUp ?? duel?.levelUp ?? widget.reward.levelUp;
    final unlocked = [...widget.reward.achievements, ...?duel?.achievements, ...?doubled?.achievements];
    return MusicSpot(
      MusicLevel.low,
      // After the stars, and the new level if there is one.
      after: Duration(seconds: levelUp == null ? 3 : 6),
      child: Scaffold(
        body: NightBackground(
          scene: GameScene.harbouq,
          veil: SceneVeil.strong,
          child: Stack(
            children: [
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          GameIconButton(icon: Icons.home_rounded, tooltip: 'عالم حربوق', onPressed: () => _leave(() => Navigator.of(context).pop())),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                daily != null ? 'تحدي حربوق اليومي' : '${widget.game.title} • المرحلة ${widget.level.number}',
                                style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              const SizedBox(height: 8),
                              _Stars(stars: r.stars, passed: r.passed),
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
                                  )
                                  .animate(delay: _verdictAt)
                                  .fadeIn(duration: 150.ms)
                                  .scale(begin: const Offset(1.8, 1.8), curve: Curves.easeOutBack, duration: 450.ms),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: StatTile(icon: '🎯', art: GameArt.magnifier, label: 'الدقة', value: '${(r.accuracy * 100).round()}٪'),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: StatTile(icon: '⏱️', art: GameArt.hourglass, label: 'الوقت', value: _time),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: StatTile(icon: '🏆', art: GameArt.trophy, label: 'النقاط', value: '${r.score}'),
                                  ),
                                ],
                              ).animate(delay: 1400.ms).fadeIn().slideY(begin: .2),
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
                                        if (widget.reward.times > 1) _Reward(text: '✨ الخبرة ×${widget.reward.times}', color: AppColors.orange),
                                        if (widget.reward.newStars > 0) _Reward(text: '\u2066+${widget.reward.newStars} ⭐\u2069', color: AppColors.gold),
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
                              ).animate(delay: 1550.ms).fadeIn().slideY(begin: .2),
                              const SizedBox(height: 10),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(child: SpeechBubble(text: _line, maxWidth: 400)),
                                  Harbouq(mood: HarbouqLines.mood(_event), size: 100),
                                ],
                              ).animate(delay: 1750.ms).fadeIn(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (daily != null) ...[
                        BigButton(label: 'شارك نتيجتك', icon: Icons.share_rounded, color: const Color(0xFF3FBF6B), onPressed: () => _shareDaily(daily)),
                        const SizedBox(height: 6),
                        Text('ارجع بكرة لتحدي جديد ☀️', style: AppText.small.copyWith(color: AppColors.cream)),
                        const SizedBox(height: 14),
                      ],
                      if (challenge != null) ...[
                        BigButton(
                          label: 'ردّ عليه بنتيجتك',
                          icon: Icons.reply_rounded,
                          color: AppColors.coral,
                          onPressed: () => shareChallenge(context, ref, game: widget.game, level: widget.level, score: r.score, answering: challenge),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (next != null)
                        BigButton(
                          label: 'المرحلة الجاية',
                          icon: Icons.fast_forward_rounded,
                          color: const Color(0xFF3FBF6B),
                          onPressed: () => _leave(() => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: next.id))),
                        ),
                      const SizedBox(height: 8),
                      if (plain)
                        Row(
                          children: [
                            Expanded(
                              child: BigButton(
                                label: 'إعادة',
                                icon: Icons.replay_rounded,
                                color: next != null ? const Color(0xFF5A3274) : AppColors.orange,
                                height: 56,
                                onPressed: () => _leave(() => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: widget.level.id))),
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
                  child: _LevelUpOverlay(key: ValueKey(level), level: level, onTap: () => _endLevelUp(level)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The player's level went up: rays, the new number slammed in, the new title.
class _LevelUpOverlay extends StatelessWidget {
  const _LevelUpOverlay({super.key, required this.level, required this.onTap});
  final int level;
  final VoidCallback onTap;

  static const _purple = Color(0xFFB57CFF);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ColoredBox(
        color: const Color(0xF2120A26),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'مستوى جديد!',
              style: AppText.title.copyWith(
                fontSize: 38,
                color: AppColors.gold,
                shadows: const [Shadow(color: Colors.black, blurRadius: 12)],
              ),
            ).animate().fadeIn(duration: 200.ms).slideY(begin: -.6, curve: Curves.easeOutBack, duration: 500.ms),
            const SizedBox(height: 8),
            SizedBox.square(
              dimension: 200,
              child: OverflowBox(
                maxWidth: 380,
                maxHeight: 380,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SunRays(size: 380, color: _purple, rays: 16).animate().fadeIn(duration: 400.ms),
                    Container(
                          width: 150,
                          height: 150,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const RadialGradient(colors: [Color(0xFF8E5BDB), Color(0xFF4B2A85)]),
                            border: Border.all(color: AppColors.gold, width: 5),
                            boxShadow: [BoxShadow(color: _purple.withValues(alpha: .7), blurRadius: 40, spreadRadius: 6)],
                          ),
                          child: Text(
                            '$level',
                            style: AppText.logo.copyWith(
                              fontSize: 78,
                              color: AppColors.cream,
                              height: 1.1,
                              shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                            ),
                          ),
                        )
                        .animate()
                        .scale(begin: const Offset(2.6, 2.6), end: const Offset(1, 1), curve: Curves.easeInCubic, duration: 300.ms)
                        .fadeIn(duration: 150.ms)
                        .then()
                        .shake(hz: 5, rotation: .04, duration: 300.ms)
                        .then()
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .scaleXY(begin: 1, end: 1.06, duration: 700.ms, curve: Curves.easeInOut),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text('لقبك الجديد', style: AppText.small.copyWith(color: Colors.white70)).animate(delay: 400.ms).fadeIn(),
            Text(
              titleFor(level),
              style: AppText.big.copyWith(fontSize: 30, color: AppColors.cream),
            ).animate(delay: 450.ms).fadeIn().scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 800.ms),
            const SizedBox(height: 22),
            Text('اضغط للمتابعة', style: AppText.small.copyWith(color: Colors.white54)).animate(delay: 1200.ms).fadeIn(),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 220.ms);
  }
}

/// The level's stars, landing one by one: each earned star slams in with a
/// rising chime and a burst, a missed one just appears dark.
class _Stars extends StatefulWidget {
  const _Stars({required this.stars, required this.passed});
  final int stars;
  final bool passed;

  @override
  State<_Stars> createState() => _StarsState();
}

class _StarsState extends State<_Stars> {
  final _keys = List.generate(3, (_) => GlobalKey());
  final _timers = <Timer>[];

  static Duration at(int i) => Duration(milliseconds: 350 + 300 * i);
  static const _sounds = [Sound.star1, Sound.star2, Sound.star3];

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 3; i++) {
      // The slam lands about 260 ms after the star starts falling.
      _timers.add(Timer(at(i) + const Duration(milliseconds: 260), () => _land(i)));
    }
  }

  void _land(int i) {
    if (!mounted) return;
    if (i >= widget.stars) {
      Sfx.instance.play(Sound.tick);
      return;
    }
    Sfx.instance.play(_sounds[i]);
    i == 2 ? Sfx.instance.heavy() : Sfx.instance.light();
    final c = Juice.centerOf(_keys[i]);
    if (c != null) Juice.burst(context, c, colors: const [AppColors.gold, AppColors.orange, AppColors.cream], count: 16 + 6 * i, spread: 90.0 + 25 * i);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (widget.passed)
            OverflowBox(
              maxWidth: 360,
              maxHeight: 360,
              child: const SunRays(size: 340, rays: 16).animate(delay: at(0)).fadeIn(duration: 600.ms),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: i == 1 ? 22 : 0),
                  child: _star(i),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _star(int i) {
    final earned = i < widget.stars;
    final star = ColorFiltered(
      key: _keys[i],
      // Stars not earned are dark silhouettes.
      colorFilter: ColorFilter.mode(earned ? Colors.transparent : const Color(0xCC1E1440), BlendMode.srcATop),
      child: Text(
        '⭐',
        style: TextStyle(
          fontSize: i == 1 ? 74 : 56,
          shadows: earned ? const [Shadow(color: Color(0xAAFFC93C), blurRadius: 24)] : null,
        ),
      ),
    );
    if (!earned) return star.animate(delay: at(i)).fadeIn(duration: 200.ms).scale(begin: const Offset(.4, .4), curve: Curves.easeOutBack, duration: 400.ms);
    return star
        .animate(delay: at(i))
        .fadeIn(duration: 100.ms)
        .scale(begin: const Offset(3, 3), end: const Offset(1, 1), curve: Curves.easeInCubic, duration: 260.ms)
        .then()
        .shake(hz: 5, rotation: .06, duration: 260.ms)
        .then(delay: (900 + 200 * i).ms)
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .rotate(begin: -.02, end: .02, duration: 1400.ms, curve: Curves.easeInOut);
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
          SizedBox(
            height: 34,
            child: winner ? const GameIcon(emoji: '👑', asset: GameArt.crown, size: 28) : null,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name, style: AppText.button.copyWith(fontSize: 18, color: winner ? AppColors.gold : AppColors.cream)),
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
