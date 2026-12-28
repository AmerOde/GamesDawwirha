import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/load_failed.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/juice.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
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
      _hintsShown = 0;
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
    replaceScreen(context, HarbouqResultScreen(game: widget.game, level: level, result: result, reward: reward, daily: day, challenge: challenge, duel: duel));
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
    final c = challenges[_index];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Row(
            children: [
              GameIconButton.back(context),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.daily != null ? 'تحدي حربوق اليومي' : widget.game.title,
                        style: AppText.big.copyWith(fontSize: 24, color: AppColors.gold),
                      ),
                    ),
                    Text(
                      widget.daily != null
                          ? 'نفس الأسئلة للكل اليوم'
                          : widget.challenge != null
                          ? '⚔️ ضد ${widget.challenge!.name}: ${widget.challenge!.score} نقطة'
                          : 'المرحلة ${level.number} • ${level.title}',
                      style: AppText.small,
                    ),
                  ],
                ),
              ),
              if (_phase != _Phase.intro && level.seconds > 0)
                TimePill(key: ValueKey('t$_index'), controller: _timer, seconds: level.seconds, onTimeUp: () => _answer(c, level.seconds, false, timeUp: true)),
            ],
          ),
          if (_phase != _Phase.intro) ...[
            const SizedBox(height: 10),
            _Dots(total: challenges.length, done: _outcomes, current: _index),
            if (level.lives > 0) ...[const SizedBox(height: 6), _Hearts(lives: level.lives, lost: _wrongs())],
          ],
          const SizedBox(height: 10),
          Expanded(
            child: _phase == _Phase.intro
                ? _Intro(game: widget.game, level: level, count: challenges.length, rules: widget.daily != null ? _dailyRules : null)
                : SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _spec.build(context, c, ChallengeHandle(answer: (ok) => _answer(c, level.seconds, ok), answered: _phase == _Phase.feedback)),
                  ),
          ),
          _footer(c, level, challenges.length),
          const SizedBox(height: 14),
        ],
      ),
    );
  }

  Widget _footer(HarbouqChallenge c, HarbouqLevel level, int count) {
    final host = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: SpeechBubble(key: ValueKey(_line), text: _line, maxWidth: 400),
          ),
        ),
        const SizedBox(width: 4),
        Harbouq(mood: HarbouqLines.mood(_event), size: 88),
      ],
    );
    return switch (_phase) {
      _Phase.intro => Column(
        children: [
          host,
          const SizedBox(height: 10),
          BigButton(label: 'يلا نبدأ', shine: true, icon: Icons.play_arrow_rounded, color: AppColors.turquoise, textColor: AppColors.ink, onPressed: _start),
        ],
      ),
      _Phase.playing => Column(
        children: [
          host,
          if (c.hints.isNotEmpty && (level.hintBudget ?? 1) > 0) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _HintButton(left: _hintsLeft(c, level), onTap: () => _hint(c, level)),
            ),
          ],
        ],
      ),
      _Phase.feedback => Column(
        children: [
          GoldPanel(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _lastCorrect ? '✅ صح عليك' : '❌ الجواب الصح',
                  style: AppText.button.copyWith(fontSize: 18, color: _lastCorrect ? AppColors.turquoise : AppColors.coral),
                ),
                const SizedBox(height: 4),
                Text(c.explanation, style: AppText.body.copyWith(fontSize: 16, height: 1.5)),
                if (_outOfLives(level)) ...[
                  const SizedBox(height: 6),
                  Text('💔 خلصت القلوب', style: AppText.button.copyWith(fontSize: 16, color: AppColors.coral)),
                ],
              ],
            ),
          ).animate().fadeIn().slideY(begin: .3),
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
              Harbouq(mood: HarbouqLines.mood(_event), size: 76),
            ],
          ),
        ],
      ),
    };
  }
}

const _dailyRules = ['٥ أسئلة من ألعاب مختلفة', 'نفس الأسئلة للكل اليوم', 'مرة وحدة باليوم، وكل يوم ورا يوم يزيد مكافأتك'];

class _Intro extends StatelessWidget {
  const _Intro({required this.game, required this.level, required this.count, this.rules});
  final HarbouqGame game;

  /// In place of the game's own rules.
  final List<String>? rules;
  final HarbouqLevel level;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset(game.asset, width: 170, height: 140, fit: BoxFit.cover),
            ).animate().scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 800.ms),
            const SizedBox(height: 14),
            GoldPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('كيف تلعب؟', style: AppText.big.copyWith(fontSize: 22, color: AppColors.gold)),
                  const SizedBox(height: 6),
                  for (final r in rules ?? game.rules)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('⭐ ', style: TextStyle(fontSize: 16)),
                          Expanded(child: Text(r, style: AppText.body.copyWith(fontSize: 17))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    level.seconds > 0 ? '$count تحديات • ${level.seconds} ثانية لكل تحدي' : '$count تحديات',
                    style: AppText.small.copyWith(color: AppColors.turquoise),
                  ),
                ],
              ),
            ).animate(delay: 200.ms).fadeIn().slideY(begin: .2),
          ],
        ),
      ),
    );
  }
}

/// Done (✓ or ✗), current (gold) and waiting dots, with "التحدي ٣ / ٤".
class _Dots extends StatelessWidget {
  const _Dots({required this.total, required this.done, required this.current});
  final int total;
  final List<ChallengeOutcome> done;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('التحدي ${current + 1} / $total', style: AppText.small.copyWith(color: AppColors.cream)),
        const SizedBox(width: 10),
        Expanded(
          child: Wrap(
            spacing: 6,
            children: [
              for (var i = 0; i < total; i++)
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < done.length
                        ? (done[i].correct ? AppColors.turquoise : AppColors.coral)
                        : i == current
                        ? AppColors.gold
                        : const Color(0xFF3A1F55),
                    border: Border.all(color: AppColors.gold.withValues(alpha: .6), width: 1.5),
                  ),
                  child: i < done.length ? Icon(done[i].correct ? Icons.check_rounded : Icons.close_rounded, size: 15, color: AppColors.ink) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The hearts of a level with lives: full ones left, broken ones lost.
class _Hearts extends StatelessWidget {
  const _Hearts({required this.lives, required this.lost});
  final int lives;
  final int lost;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < lives; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Text(
              i < lives - lost ? '❤️' : '🖤',
              style: const TextStyle(fontSize: 22),
            ).animate(key: ValueKey('h$i${i < lives - lost}')).scale(begin: const Offset(1.5, 1.5), duration: 300.ms),
          ),
      ],
    );
  }
}

class _HintButton extends StatelessWidget {
  const _HintButton({required this.left, required this.onTap});
  final int left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: left > 0 ? onTap : null,
      child: Opacity(
        opacity: left > 0 ? 1 : .45,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF8A5A12), width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('💡', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text('تلميح', style: AppText.button.copyWith(fontSize: 17, color: AppColors.ink)),
              const SizedBox(width: 6),
              CircleAvatar(
                radius: 11,
                backgroundColor: AppColors.coral,
                child: Text('$left', style: AppText.small.copyWith(fontSize: 13, color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaveDailyDialog extends StatelessWidget {
  const _LeaveDailyDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF2E1846),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.gold, width: 2),
      ),
      title: Text('بتطلع؟', style: AppText.big.copyWith(color: AppColors.gold)),
      content: Text('تحدي اليوم مرة وحدة بس. إذا طلعت، تنحسب نتيجتك لين هنا والباقي غلط.', style: AppText.body.copyWith(color: AppColors.cream)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('اطلع', style: AppText.button.copyWith(fontSize: 16, color: Colors.white60)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('أكمل', style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise)),
        ),
      ],
    );
  }
}
