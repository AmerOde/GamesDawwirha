import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_dialog.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/medal.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/rule_row.dart';
import '../../widgets/scroll_shade.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/step_coins.dart';
import '../../widgets/tokens.dart';
import '../engine/content.dart';
import '../engine/game_spec.dart';
import '../engine/progress.dart';
import '../engine/scoring.dart';
import '../daily/harbouq_daily.dart';
import '../friends/challenge_code.dart';
import '../games/genius.dart';
import '../games/registry.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../widgets/hint_pill.dart';
import '../widgets/time_pill.dart';
import 'result_screen.dart';

enum _Phase { intro, playing, feedback }

/// Plays one level of a game: intro, each challenge with its timer and
/// hints, حربوق's reaction and the explanation, then the result.
class HarbouqPlayScreen extends ConsumerStatefulWidget {
  const HarbouqPlayScreen({super.key, required this.game, required this.level, this.challenge}) : daily = null;

  /// Today's challenge: five questions from different games.
  const HarbouqPlayScreen.daily({super.key, required int this.daily}) : game = HarbouqGame.genius, level = '', challenge = null;

  final HarbouqGame game;

  /// The level's id.
  final String level;

  /// The day (yyyymmdd) when playing the daily challenge.
  final int? daily;

  /// A friend's challenge being answered on this level.
  final ChallengeCode? challenge;

  @override
  ConsumerState<HarbouqPlayScreen> createState() => _HarbouqPlayScreenState();
}

class _HarbouqPlayScreenState extends ConsumerState<HarbouqPlayScreen> {
  _Phase _phase = _Phase.intro;
  int _index = 0;
  final _outcomes = <ChallengeOutcome>[];
  final _timer = TimePillController();
  final _shake = ShakeController();

  /// Right answers in a row; from two on, each one is cheered.
  int _streak = 0;

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  /// The right answer, among what there is to pick from.
  final _right = GlobalKey();

  /// How much room the question has had: a board does not change its shape when
  /// there is less of it, it is only drawn smaller.
  double _room = 0;

  int _hintsShown = 0;
  int _hintsUsed = 0;
  bool _lastCorrect = false;
  late HarbouqEvent _event = HarbouqEvent.levelStart;
  late String _line = HarbouqLines.line(_event);
  bool _saving = false;

  GameSpec get _spec => widget.daily != null ? const GeniusSpec() : gameSpecs[widget.game]!;

  void _react(HarbouqEvent e) => setState(() {
    _event = e;
    _line = HarbouqLines.line(e);
  });

  void _start() {
    final day = widget.daily;
    if (day != null) ref.read(harbouqStoreProvider.future).then((s) => s.startDaily(day));
    Sfx.instance.play(Sound.whoosh);
    setState(() {
      _phase = _Phase.playing;
      _room = 0;
      _hintsShown = 0;
      _line = HarbouqLines.line(HarbouqEvent.levelStart);
    });
  }

  void _answer(HarbouqChallenge c, int seconds, bool correct, {bool timeUp = false}) {
    if (_phase != _Phase.playing) return;
    final ms = timeUp ? seconds * 1000 : _timer.elapsedMs;
    _timer.stop();
    final o = ChallengeOutcome(correct: correct, ms: ms, limitMs: seconds * 1000, hints: _hintsShown);
    _outcomes.add(o);
    _lastCorrect = correct;
    Sfx.instance
      ..play(correct ? Sound.correct : Sound.wrong)
      ..medium();
    _cheer(correct, timeUp: timeUp);
    final e = timeUp
        ? HarbouqEvent.timeUp
        : !correct
        ? HarbouqEvent.wrong
        : c.hard && _hintsShown == 0
        ? HarbouqEvent.hardSolved
        : _hintsShown > 0
        ? HarbouqEvent.correctWithHint
        : o.fast
        ? HarbouqEvent.correctFast
        : HarbouqEvent.correct;
    _phase = _Phase.feedback;
    _react(e);
  }

  /// What is said about an answer takes some of the room: when the game has made
  /// itself smaller for that, the right one still has to be in sight.
  void _showRight() {
    if (_phase != _Phase.feedback) return;
    if (_right.currentContext case final at?) {
      Scrollable.ensureVisible(at, alignment: .5, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  /// A burst for a right answer (a flame from two in a row), a shake for a miss.
  void _cheer(bool correct, {required bool timeUp}) {
    if (!correct) {
      _streak = 0;
      _shake.shake(timeUp ? .7 : 1);
      return;
    }
    _streak++;
    final size = MediaQuery.sizeOf(context);
    final at = Offset(size.width / 2, size.height * .42);
    Juice.burst(context, at, colors: const [AppColors.turquoise, AppColors.gold, AppColors.cream], count: 14 + 3 * min(_streak, 6));
    if (_streak >= 2) {
      final n = _streak;
      Future.delayed(const Duration(milliseconds: 160), () {
        if (!mounted) return;
        Sfx.instance.play(Sound.streak);
        Juice.flyText(context, at, '🔥×$n', color: AppColors.orange);
      });
    }
  }

  /// Hints still on offer for [c]: its own, capped by the level's budget.
  int _hintsLeft(HarbouqChallenge c, HarbouqLevel level) {
    final own = c.hints.length - _hintsShown;
    final budget = level.hintBudget;
    return budget == null ? own : min(own, budget - _hintsUsed);
  }

  int _wrongs() => _outcomes.where((o) => !o.correct).length;

  /// The hearts are gone: the level ends after this feedback.
  bool _outOfLives(HarbouqLevel level) => level.lives > 0 && _wrongs() >= level.lives;

  void _hint(HarbouqChallenge c, HarbouqLevel level) {
    if (_hintsLeft(c, level) <= 0) return;
    Sfx.instance.play(Sound.pop);
    setState(() {
      _event = HarbouqEvent.hint;
      _line = c.hints[_hintsShown];
      _hintsShown++;
      _hintsUsed++;
    });
  }

  /// Leaving the daily challenge half way: asks first, then counts what was
  /// answered, the rest as wrong. Today's one play is used up either way.
  Future<void> _leaveDaily(int count, int seconds) async {
    final leave = await showDialog<bool>(context: context, builder: (_) => const _LeaveDailyDialog());
    if (leave != true || _saving || !mounted) return;
    _saving = true;
    _timer.stop();
    final day = widget.daily!;
    final store = await ref.read(harbouqStoreProvider.future);
    await store.finishDaily(day, yesterdayOf(day), LevelResult.cutShort(List.of(_outcomes), count, seconds * 1000));
    ref.invalidate(harbouqStoreProvider);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _next(HarbouqLevel level, int count) async {
    if (_index + 1 < count && !_outOfLives(level)) {
      setState(() {
        _index++;
        _phase = _Phase.playing;
        _room = 0;
        _hintsShown = 0;
        _event = HarbouqEvent.levelStart;
        _line = HarbouqLines.line(HarbouqEvent.levelStart);
      });
      return;
    }
    if (_saving) return;
    _saving = true;
    final result = LevelResult.cutShort(List.of(_outcomes), count, level.seconds * 1000);
    final store = await ref.read(harbouqStoreProvider.future);
    final day = widget.daily;
    final challenge = widget.challenge;
    final LevelReward reward;
    LevelReward? duel;
    if (day != null) {
      reward = await store.finishDaily(day, yesterdayOf(day), result);
    } else {
      reward = await store.finish(widget.game, widget.level, result);
      if (challenge != null) {
        duel = await store.duel(code: challenge.key, friendId: challenge.playerId, friendName: challenge.name, mine: result.score, theirs: challenge.score);
      }
    }
    ref.invalidate(harbouqStoreProvider);
    if (!mounted) return;
    replaceScreen(
      context,
      HarbouqResultScreen(
        game: widget.game,
        level: level,
        result: result,
        reward: reward,
        progress: store.progress,
        daily: day,
        challenge: challenge,
        duel: duel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.daily != null
        ? ref.watch(harbouqDailyProvider(widget.daily!))
        : ref.watch(harbouqLevelsProvider(widget.game)).whenData((all) => all.byId(widget.level)!);
    final dailyLevel = level.value;
    final guard = widget.daily != null && _phase != _Phase.intro && !_saving && dailyLevel != null;
    return PopScope(
      canPop: !guard,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && guard) _leaveDaily(dailyLevel.items.length, dailyLevel.seconds);
      },
      child: MusicSpot(
        MusicLevel.none,
        child: Scaffold(
          body: NightBackground(
            scene: GameScene.investigation,
            veil: SceneVeil.strong,
            ahead: (_) => HarbouqMood.reactions,
            child: Shaker(
              controller: _shake,
              flash: AppColors.coral,
              child: SafeArea(
                child: level.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
                  error: (_, _) => LoadFailed(
                    onRetry: () =>
                        widget.daily != null ? ref.invalidate(harbouqDailyProvider(widget.daily!)) : ref.invalidate(harbouqLevelsProvider(widget.game)),
                  ),
                  data: _body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(HarbouqLevel level) {
    final challenges = [for (final j in level.items) _spec.parse(j)];
    final c = challenges[_index], challenge = widget.challenge;
    Widget sides(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _side),
      child: child,
    );
    return Column(
      children: [
        const SizedBox(height: 8),
        sides(
          Row(
            children: [
              GameIconButton.back(context),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShowTitle(widget.daily != null ? 'تحدي حربوق اليومي' : widget.game.title, size: 28),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 3),
                      child: Row(
                        spacing: 5,
                        children: [
                          if (challenge != null) const GameIcon(emoji: '⚔️', asset: GameArt.duel, size: 17),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                widget.daily != null
                                    ? 'نفس الأسئلة للكل اليوم'
                                    : challenge != null
                                    ? 'ضد ${challenge.name}: ${challenge.score} نقطة'
                                    : 'المرحلة ${level.number} • ${level.title}',
                                style: AppText.small,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_phase != _Phase.intro && level.seconds > 0)
                TimePill(key: ValueKey('t$_index'), controller: _timer, seconds: level.seconds, onTimeUp: () => _answer(c, level.seconds, false, timeUp: true)),
            ],
          ),
        ),
        if (_phase != _Phase.intro) ...[
          const SizedBox(height: 4),
          sides(
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: StepCoins(
                    count: challenges.length,
                    index: _outcomes.length,
                    marks: [for (final o in _outcomes) o.correct],
                    lit: _phase == _Phase.playing,
                    size: 25,
                    gap: 9,
                  ),
                ),
                if (level.lives > 0) _Hearts(lives: level.lives, lost: _wrongs()),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: _phase == _Phase.intro
              ? sides(_Briefing(game: widget.game, level: level, count: challenges.length, rules: widget.daily != null ? _dailyRules : null))
              : ScrollShade(
                  key: ValueKey(_index),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final now = box.maxHeight - _under;
                      if (_phase == _Phase.playing) _room = max(_room, now);
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(_side, 0, _side, _under),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: now),
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          onEnd: _showRight,
                          builder: (_, high, game) => Squeeze(high: high, child: game!),
                          child: _spec.build(
                            context,
                            c,
                            ChallengeHandle(answer: (ok) => _answer(c, level.seconds, ok), answered: _phase == _Phase.feedback, room: _room, place: _right),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
        sides(_footer(c, level, challenges.length)),
        const SizedBox(height: 12),
      ],
    );
  }

  /// What is left free at the sides of the screen, and under the game.
  static const _side = 14.0, _under = 8.0;

  Widget _footer(HarbouqChallenge c, HarbouqLevel level, int count) {
    final hints = _phase == _Phase.playing && c.hints.isNotEmpty && (level.hintBudget ?? 1) > 0;
    final host = HarbouqRow(
      mood: HarbouqLines.mood(_event),
      line: _line,
      // His hints are what he is asked for.
      below: hints ? HintPill(left: _hintsLeft(c, level), onTap: () => _hint(c, level)) : null,
    );
    return switch (_phase) {
      _Phase.intro => Column(
        children: [
          host,
          const SizedBox(height: 10),
          BigButton(label: 'يلا نبدأ', shine: true, icon: Icons.play_arrow_rounded, color: AppColors.turquoise, textColor: AppColors.ink, onPressed: _start),
        ],
      ),
      _Phase.playing => host,
      _Phase.feedback => Column(
        children: [
          _Verdict(
            right: _lastCorrect,
            text: c.explanation,
            over: _outOfLives(level),
          ).animate().fadeIn(duration: 200.ms).slideY(begin: .3, curve: Curves.easeOutBack),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: BigButton(
                  label: _index + 1 < count && !_outOfLives(level) ? 'اللي بعده' : 'النتيجة',
                  icon: Icons.arrow_forward_rounded,
                  height: 60,
                  onPressed: () => _next(level, count),
                ),
              ),
              const SizedBox(width: 8),
              HarbouqMedal(mood: HarbouqLines.mood(_event), size: 84),
            ],
          ),
        ],
      ),
    };
  }
}

/// How it went, and why.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.right, required this.text, required this.over});
  final bool right;
  final String text;

  /// It took the last heart.
  final bool over;

  @override
  Widget build(BuildContext context) => ShowCard(
    color: right ? const Color(0xFF12A07F) : const Color(0xFFD9364A),
    fit: CardFit.hug,
    high: 40,
    padding: const EdgeInsets.fromLTRB(14, 9, 14, 6),
    band: Row(
      children: [
        const SizedBox(width: 6),
        Medal.icon(right ? Icons.check_rounded : Icons.close_rounded, size: 30, look: right ? SlabLook.right : SlabLook.wrong),
        const SizedBox(width: 8),
        Expanded(
          child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle.cream(right ? 'صح عليك!' : 'الجواب الصح', size: 23)),
        ),
        if (over)
          const Padding(
            padding: EdgeInsetsDirectional.only(end: 8),
            child: Row(spacing: 5, children: [TokenRow.heart(size: 22, lit: false), ShowTitle.cream('خلصت القلوب', size: 19)]),
          ),
      ],
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppText.body.copyWith(fontSize: 16.5, height: 1.45, color: AppColors.ink),
    ),
  );
}

const _dailyRules = ['5 أسئلة من ألعاب مختلفة', 'نفس الأسئلة للكل اليوم', 'مرة وحدة باليوم، وكل يوم ورا يوم يزيد مكافأتك'];

/// What the level is about, before it starts: the picture of the game, its
/// rules, and how much there is to do.
class _Briefing extends StatelessWidget {
  const _Briefing({required this.game, required this.level, required this.count, this.rules});
  final HarbouqGame game;

  /// In place of the game's own rules.
  final List<String>? rules;
  final HarbouqLevel level;
  final int count;

  @override
  Widget build(BuildContext context) {
    final high = fitted(context, 138, 176);
    return Center(
      child: SingleChildScrollView(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            ShowCard(
              color: game.color,
              fit: CardFit.hug,
              high: high,
              padding: const EdgeInsets.fromLTRB(16, 26, 16, 8),
              band: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(ShowCard.radius - ShowCard.gold)),
                child: Image.asset(game.asset, fit: BoxFit.cover, width: double.infinity, filterQuality: FilterQuality.medium),
              ),
              child: Column(
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: RuleList(
                      children: [
                        for (final (i, r) in (rules ?? game.rules).indexed)
                          RuleRow(r, number: i + 1, size: 18, color: AppColors.ink).animate(delay: (250 + 160 * i).ms).fadeIn().slideX(begin: .15),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      spacing: 10,
                      children: [
                        _Fact(art: GameArt.mystery, text: '$count تحديات'),
                        if (level.seconds > 0) _Fact(art: GameArt.hourglass, text: '${level.seconds} ثانية لكل تحدي'),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 450.ms),
            Positioned(
              top: high - 8,
              child: Slab(
                look: SlabLook.gold,
                radius: 15,
                depth: 4,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('كيف تلعب؟', style: AppText.big.copyWith(fontSize: 22, height: 1.45, color: AppColors.ink)),
              ).animate(delay: 200.ms).fadeIn(duration: 120.ms).scale(curve: Curves.easeOutBack),
            ),
          ],
        ),
      ),
    );
  }
}

/// A number to know before it starts, with its picture.
class _Fact extends StatelessWidget {
  const _Fact({required this.art, required this.text});
  final String art, text;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.violet,
    radius: 15,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 3, 14, 3),
    child: Row(
      spacing: 6,
      children: [
        ArtImage(art, width: 26, height: 26),
        Text(text, style: AppText.button.copyWith(fontSize: 16, color: AppColors.cream)),
      ],
    ),
  );
}

/// The hearts of a level with lives: those that are lost are dark.
class _Hearts extends StatelessWidget {
  const _Hearts({required this.lives, required this.lost});
  final int lives;
  final int lost;

  @override
  Widget build(BuildContext context) => TokenRow(
    Token.heart,
    lives - lost,
    of: lives,
    size: 28,
    gap: 4,
  ).animate(key: ValueKey(lost)).scale(begin: Offset(lost == 0 ? 1 : 1.35, lost == 0 ? 1 : 1.35), duration: 350.ms, curve: Curves.easeOutBack);
}

class _LeaveDailyDialog extends StatelessWidget {
  const _LeaveDailyDialog();

  @override
  Widget build(BuildContext context) => GameDialog(
    title: 'بتطلع؟',
    text: 'تحدي اليوم مرة وحدة بس. إذا طلعت، تنحسب نتيجتك لين هنا والباقي غلط.',
    art: GameArt.daily,
    choices: [DialogChoice('أكمل', () => Navigator.of(context).pop(false)), DialogChoice.quiet('اطلع', () => Navigator.of(context).pop(true))],
  );
}
