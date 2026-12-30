import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/numbers.dart';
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
import '../daily/harbouq_daily.dart';
import '../engine/content.dart';
import '../engine/game_spec.dart';
import '../engine/progress.dart';
import '../engine/ranks.dart';
import '../engine/scoring.dart';
import '../friends/challenge_code.dart';
import '../games/mix.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import '../make/mixer.dart';
import '../road/road.dart';
import '../widgets/hint_pill.dart';
import '../widgets/time_pill.dart';
import 'result_screen.dart';

enum _Phase { intro, rules, playing, feedback }

/// Plays a stop of the road, a run without an end, or the challenge of the day:
/// what it is about, each challenge with its clock and hints, حربوق's reaction
/// and the explanation, then the result.
class HarbouqPlayScreen extends ConsumerStatefulWidget {
  /// A stop of the road.
  const HarbouqPlayScreen.road(String this.stop, {super.key, this.challenge}) : game = HarbouqGame.road, daily = null;

  /// Challenge after challenge of [game], until the hearts are gone; of all the
  /// games for [HarbouqGame.genius].
  const HarbouqPlayScreen.run(this.game, {super.key, this.challenge}) : stop = null, daily = null;

  /// Today's challenge, the same for everybody.
  const HarbouqPlayScreen.daily({super.key, required int this.daily}) : game = HarbouqGame.genius, stop = null, challenge = null;

  final HarbouqGame game;

  /// The id of a stop of the road.
  final String? stop;

  /// The day (yyyymmdd) when playing the daily challenge.
  final int? daily;

  /// A friend's challenge being answered here.
  final ChallengeCode? challenge;

  bool get isRun => stop == null && daily == null;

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

  /// The run that is played, and what of it has been made so far.
  late final Run _run;
  HarbouqLevel? _endless;
  final _made = <MixItem>[];
  Timer? _ahead;

  @override
  void dispose() {
    _ahead?.cancel();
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

  /// What is made easier here: what the ranks bring, or with a friend's
  /// challenge what theirs brought them. Nothing in the challenge of the day.
  late final Set<Perk> _aids;

  /// The first hint of all, for whoever has the rank for that.
  int get _free => _aids.contains(Perk.lens) && _hintsShown > 0 && _hintsUsed == _hintsShown ? 1 : 0;

  HarbouqProgress get _progress => ref.read(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();

  @override
  void initState() {
    super.initState();
    _aids = widget.daily != null
        ? const {}
        : widget.challenge?.aids ??
              {
                for (final p in Perk.values)
                  if (_progress.has(p)) p,
              };
  }

  /// What is played. A run is put together here, and goes on being the same.
  AsyncValue<HarbouqLevel> _load() {
    if (widget.daily case final day?) return ref.watch(harbouqDailyProvider(day));
    if (widget.stop case final stop?) return ref.watch(roadProvider).whenData((road) => road.byId(stop) ?? (throw StateError('no stop $stop')));
    return ref.watch(poolsProvider).whenData((pools) {
      if (_endless case final run?) return run;
      _run = Run(widget.game, widget.challenge?.seed ?? Run.newSeed(), pools);
      return _endless = HarbouqLevel(
        id: _run.id,
        title: widget.game.title,
        more: _run.at,
        lives: HarbouqNumbers.runLives + (_aids.contains(Perk.heart) ? 1 : 0),
      );
    });
  }

  void _reload() {
    if (widget.daily case final day?) {
      ref
        ..invalidate(poolsProvider)
        ..invalidate(harbouqDailyProvider(day));
    } else {
      ref.invalidate(widget.stop != null ? roadProvider : poolsProvider);
    }
  }

  MixItem _item(HarbouqLevel level, int i) {
    if (level.more case final more?) {
      while (_made.length <= i) {
        _made.add(more(_made.length));
      }
      return _made[i];
    }
    return level.items[i];
  }

  int _secondsFor(MixItem c) => c.seconds == 0 ? 0 : c.seconds + (_aids.contains(Perk.time) ? HarbouqNumbers.extraSeconds : 0);

  static String _rulesOf(HarbouqGame g) => 'rules_${g.id}';

  void _start(HarbouqLevel level) {
    final day = widget.daily, all = widget.isRun && widget.game != HarbouqGame.genius;
    ref.read(harbouqStoreProvider.future).then((s) {
      if (day != null) s.startDaily(day);
      // The card before a run of one game has the rules of it.
      if (all) s.update((p) => p.hearing(_rulesOf(widget.game)));
    });
    Sfx.instance.play(Sound.whoosh);
    _begin(level, known: all);
  }

  /// The next challenge, or first how that game goes when it is a new one.
  void _begin(HarbouqLevel level, {bool known = false}) => setState(() {
    final game = _item(level, _index).game;
    _phase = known || _progress.told.contains(_rulesOf(game)) ? _Phase.playing : _Phase.rules;
    _room = 0;
    _hintsShown = 0;
    _event = HarbouqEvent.levelStart;
    _line = _phase == _Phase.rules ? 'لعبة جديدة عليك! اقرأ كيف تلعبها، والوقت واقف' : _opener(_item(level, _index));
  });

  /// What he says to a challenge when it begins.
  String _opener(MixItem c) => c.intro ?? HarbouqLines.line(HarbouqEvent.levelStart);

  void _understood(MixItem c) {
    ref.read(harbouqStoreProvider.future).then((s) => s.update((p) => p.hearing(_rulesOf(c.game))));
    Sfx.instance.play(Sound.whoosh);
    setState(() {
      _phase = _Phase.playing;
      _line = _opener(c);
    });
  }

  void _answer(MixItem c, HarbouqLevel level, bool correct, {bool timeUp = false}) {
    if (_phase != _Phase.playing) return;
    final ms = timeUp ? _secondsFor(c) * 1000 : _timer.elapsedMs;
    _timer.stop();
    final o = ChallengeOutcome(correct: correct, ms: ms, limitMs: c.seconds * 1000, hints: _hintsShown, free: _free, game: c.game);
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
    setState(() {
      _phase = _Phase.feedback;
      _event = e;
      _line = HarbouqLines.line(e);
    });
    // Some take a moment to be made: that is now, while this one is read.
    if (level.more != null && !_outOfLives(level)) _ahead = Timer(const Duration(milliseconds: 900), () => _item(level, _index + 1));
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

  int _wrongs() => _outcomes.where((o) => !o.correct).length;

  /// The hearts are gone: it ends after this feedback.
  bool _outOfLives(HarbouqLevel level) => level.lives > 0 && _wrongs() >= level.lives;

  bool _goesOn(HarbouqLevel level) => !_outOfLives(level) && (level.more != null || _index + 1 < level.items.length);

  /// How many hints can still be paid for: with lenses, or out of those that
  /// come with the challenge of the day.
  int _lenses(HarbouqLevel level) => level.hintBudget == null ? _progress.lenses : level.hintBudget! - _hintsUsed;

  void _hint(MixItem c, HarbouqLevel level) {
    if (_hintsShown >= c.hints.length) return;
    if (_lenses(level) <= 0) {
      Sfx.instance.play(Sound.pop);
      return setState(() {
        _event = HarbouqEvent.noLens;
        _line = level.hintBudget == null ? HarbouqLines.line(_event) : 'خلصت عدسات اليوم… الباقي على مخك';
      });
    }
    if (level.hintBudget == null) ref.read(harbouqStoreProvider).value?.update((p) => p.withLensUsed());
    Sfx.instance.play(Sound.pop);
    setState(() {
      _event = HarbouqEvent.hint;
      _line = c.hints[_hintsShown];
      _hintsShown++;
      _hintsUsed++;
    });
  }

  /// Leaving where it counts as played: asks first, then takes what was
  /// answered. Today's challenge can't be played again, a run ends here.
  Future<void> _quit(HarbouqLevel level) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (_) => _LeaveDialog(daily: widget.daily != null),
    );
    if (leave != true || _saving || !mounted) return;
    _timer.stop();
    if (widget.isRun) return _finish(level);
    _saving = true;
    final day = widget.daily!;
    final store = await ref.read(harbouqStoreProvider.future);
    await store.finishDaily(day, yesterdayOf(day), LevelResult.cutShort(List.of(_outcomes), level.items.length));
    ref.invalidate(harbouqStoreProvider);
    if (mounted) Navigator.of(context).pop();
  }

  void _next(HarbouqLevel level) {
    if (!_goesOn(level)) {
      _finish(level);
      return;
    }
    _index++;
    _begin(level);
  }

  Future<void> _finish(HarbouqLevel level) async {
    if (_saving) return;
    _saving = true;
    final result = widget.isRun ? LevelResult(List.of(_outcomes), run: true) : LevelResult.cutShort(List.of(_outcomes), level.items.length);
    final store = await ref.read(harbouqStoreProvider.future);
    final day = widget.daily, challenge = widget.challenge;
    final LevelReward reward;
    LevelReward? duel;
    if (day != null) {
      reward = await store.finishDaily(day, yesterdayOf(day), result);
    } else {
      reward = widget.isRun
          ? await store.finishRun(widget.game, result)
          : await store.finish(widget.game, level.id, result, chest: level.chest, boss: level.boss);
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
        aids: _aids,
        daily: day,
        challenge: challenge,
        duel: duel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _load(), level = loaded.value;
    // So that the lenses are there to be counted.
    ref.watch(harbouqStoreProvider);
    final asks = level != null && !_saving && (widget.daily != null ? _phase != _Phase.intro : widget.isRun && _outcomes.isNotEmpty);
    return PopScope(
      canPop: !asks,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && asks) _quit(level);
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
                child: loaded.when(
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
                  error: (_, _) => LoadFailed(onRetry: _reload),
                  data: _body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Widget _sides(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    child: child,
  );

  Widget _body(HarbouqLevel level) {
    final intro = _phase == _Phase.intro, c = intro ? null : _item(level, _index);
    return Column(
      children: [
        const SizedBox(height: 8),
        _sides(_top(level, c)),
        if (c != null) ...[const SizedBox(height: 4), _sides(_score(level))],
        const SizedBox(height: 8),
        Expanded(
          child: switch (_phase) {
            _Phase.intro => _sides(_intro(level)),
            _Phase.rules => _sides(_Briefing(key: ValueKey(c!.game), game: c.game)),
            _ => ScrollShade(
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
                      child: c!.build(
                        context,
                        ChallengeHandle(
                          answer: (ok) => _answer(c, level, ok),
                          answered: _phase == _Phase.feedback,
                          hints: _hintsShown,
                          spare: _aids.contains(Perk.spare) ? 1 : 0,
                          room: _room,
                          place: _right,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          },
        ),
        _sides(_footer(level, c)),
        const SizedBox(height: 12),
      ],
    );
  }

  /// Where this is, and the clock.
  Widget _top(HarbouqLevel level, MixItem? c) {
    final challenge = widget.challenge, stop = widget.stop != null;
    final title = c?.game.title ?? (widget.daily != null ? 'تحدي حربوق اليومي' : widget.game.title);
    final chapter = stop ? ref.read(roadProvider).value?.chapterOf(level) : null;
    final sub = challenge != null
        ? 'ضد ${challenge.name}: ${challenge.score} نقطة'
        : stop
        ? (c == null ? '${chapter?.title} • المحطة ${level.number}' : level.title)
        : widget.daily != null
        ? 'نفس الألغاز للكل اليوم'
        : c == null
        ? 'رقمك: ${_progress.runOf(widget.game).most}'
        : 'اللغز ${_index + 1}';
    return Row(
      children: [
        GameIconButton.back(context),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShowTitle(title, size: 28),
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
                        child: Text(sub, style: AppText.small),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (c != null && _phase != _Phase.rules && c.seconds > 0)
          TimePill(key: ValueKey('t$_index'), controller: _timer, seconds: _secondsFor(c), onTimeUp: () => _answer(c, level, false, timeUp: true)),
      ],
    );
  }

  /// How it goes so far.
  Widget _score(HarbouqLevel level) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: level.more == null
            ? StepCoins(
                count: level.items.length,
                index: _outcomes.length,
                marks: [for (final o in _outcomes) o.correct],
                lit: _phase == _Phase.playing,
                size: 25,
                gap: 9,
              )
            : _Solved(_outcomes.length - _wrongs(), record: _progress.runOf(widget.game).most),
      ),
      if (level.lives > 0) _Hearts(lives: level.lives, lost: _wrongs()),
    ],
  );

  Widget _intro(HarbouqLevel level) {
    final run = _progress.runOf(widget.game);
    if (widget.stop != null) return _StopCard(level);
    if (widget.daily != null) return const _Briefing(game: HarbouqGame.genius, art: GameArt.daily, rules: _dailyRules, title: 'خمس ألغاز لليوم');
    return _Briefing(
      game: widget.game,
      facts: [
        _Fact(head: const TokenRow.heart(size: 22), text: level.lives == 3 ? '3 قلوب' : '${level.lives} قلوب'),
        _Fact(art: GameArt.bigTrophy, text: run.most == 0 ? 'أول مرة' : 'رقمك ${run.most}'),
      ],
    );
  }

  /// What is left free at the sides of the screen, and under the game.
  static const _side = 14.0, _under = 8.0;

  Widget _footer(HarbouqLevel level, MixItem? c) {
    if (_phase == _Phase.feedback) {
      return Column(
        children: [
          _Verdict(
            right: _lastCorrect,
            text: c!.explanation,
            over: _outOfLives(level),
          ).animate().fadeIn(duration: 200.ms).slideY(begin: .3, curve: Curves.easeOutBack),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: BigButton(label: _goesOn(level) ? 'اللي بعده' : 'النتيجة', icon: Icons.arrow_forward_rounded, height: 60, onPressed: () => _next(level)),
              ),
              const SizedBox(width: 8),
              HarbouqMedal(mood: HarbouqLines.mood(_event), size: 84),
            ],
          ),
        ],
      );
    }
    final mood = HarbouqLines.mood(_event);
    if (_phase == _Phase.playing) {
      // His hints are what he is asked for.
      final hints = c!.hints.isEmpty ? null : HintPill(left: max(0, _lenses(level)), on: _hintsShown < c.hints.length, onTap: () => _hint(c, level));
      return c.from.tall ? HarbouqStrip(mood: mood, line: _line, below: hints) : HarbouqRow(mood: mood, line: _line, below: hints);
    }
    final line = _phase == _Phase.rules ? _line : level.why ?? (widget.isRun ? 'كل ما تحل، يصعب أكثر… خلّنا نشوف وين توصل!' : _line);
    return Column(
      children: [
        HarbouqRow(mood: _phase == _Phase.rules ? HarbouqMood.point : HarbouqMood.investigate, line: line),
        const SizedBox(height: 10),
        BigButton(
          label: _phase == _Phase.rules ? 'فهمت، يلا!' : 'يلا نبدأ',
          shine: true,
          icon: Icons.play_arrow_rounded,
          color: AppColors.turquoise,
          textColor: AppColors.ink,
          onPressed: () => c == null ? _start(level) : _understood(c),
        ),
      ],
    );
  }
}

/// How many are solved in a run, next to the most there ever were.
class _Solved extends StatelessWidget {
  const _Solved(this.solved, {required this.record});
  final int solved, record;

  @override
  Widget build(BuildContext context) {
    final best = solved > record;
    return Slab(
      look: best && record > 0 ? SlabLook.gold : SlabLook.night,
      radius: 14,
      depth: 3,
      padding: const EdgeInsetsDirectional.fromSTEB(5, 1, 12, 1),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          Medal.text(
            '$solved',
            size: 27,
            look: SlabLook.right,
          ).animate(key: ValueKey(solved)).scale(begin: Offset(solved == 0 ? 1 : 1.5, solved == 0 ? 1 : 1.5), duration: 300.ms, curve: Curves.easeOutBack),
          Text(
            best && record > 0 ? 'رقم قياسي!' : (record == 0 ? 'لغز محلول' : 'رقمك $record'),
            style: AppText.button.copyWith(fontSize: 15.5, height: 1.4, color: best && record > 0 ? AppColors.ink : AppColors.cream),
          ),
        ],
      ),
    );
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

const _dailyRules = ['5 ألغاز من ألعاب مختلفة', 'نفس الألغاز للكل اليوم', 'مرة وحدة باليوم، وكل يوم ورا يوم يزيد مكافأتك'];

/// How a game goes, before it is played: its picture, its rules, and what else
/// there is to know.
class _Briefing extends StatelessWidget {
  const _Briefing({super.key, required this.game, this.rules, this.art, this.title = 'كيف تلعب؟', this.facts = const []});
  final HarbouqGame game;

  /// In place of the game's own rules and picture.
  final List<String>? rules;
  final String? art;
  final String title;
  final List<Widget> facts;

  @override
  Widget build(BuildContext context) {
    final high = fitted(context, 138, 176);
    return _InTheMiddle(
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
              child: art == null
                  ? Image.asset(game.asset, fit: BoxFit.cover, width: double.infinity, filterQuality: FilterQuality.medium)
                  : Stack(
                      alignment: Alignment.center,
                      children: [
                        const Positioned.fill(
                          child: FittedBox(fit: BoxFit.cover, child: SunRays(size: 300, rays: 16)),
                        ),
                        ArtImage(art!, height: high * .82),
                      ],
                    ),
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
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(spacing: 10, children: facts),
                  ),
                ],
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
              child: Text(title, style: AppText.big.copyWith(fontSize: 22, height: 1.45, color: AppColors.ink)),
            ).animate(delay: 200.ms).fadeIn(duration: 120.ms).scale(curve: Curves.easeOutBack),
          ),
        ],
      ),
    );
  }
}

/// A card in the middle of the room there is, drawn a little smaller where
/// there is less of it than it needs.
class _InTheMiddle extends StatelessWidget {
  const _InTheMiddle({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: room.maxHeight),
        child: Center(
          child: Squeeze(high: room.maxHeight, child: child),
        ),
      ),
    ),
  );
}

/// A stop of the road before it starts: what is waiting there.
class _StopCard extends ConsumerWidget {
  const _StopCard(this.stop);
  final HarbouqLevel stop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final done = p.record(HarbouqGame.road, stop.id), color = stop.boss ? const Color(0xFFC4314F) : const Color(0xFF6A3FC4);
    final games = [for (final item in stop.items) item.game], kinds = {...games}, small = kinds.length > 3;
    return _InTheMiddle(
      child: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            ShowCard(
              color: color,
              fit: CardFit.hug,
              high: 84,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              band: Padding(
                padding: const EdgeInsets.fromLTRB(14, 34, 14, 2),
                child: Center(child: ShowTitle.cream(stop.title, size: 32)),
              ),
              child: Column(
                spacing: small ? 6 : 8,
                children: [
                  for (final (i, game) in kinds.indexed)
                    _Waiting(
                      game,
                      times: games.where((g) => g == game).length,
                      small: small,
                    ).animate(delay: (220 + 120 * i).ms).fadeIn(duration: 180.ms).slideX(begin: .2, curve: Curves.easeOutBack),
                  if (stop.lives > 0 || (stop.chest > 0 && done.stars == 0) || done.best > 0)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        spacing: 8,
                        children: [
                          if (stop.lives > 0) _Fact(head: const TokenRow.heart(size: 22), text: '${stop.lives} قلوب'),
                          if (stop.chest > 0 && done.stars == 0) const _Fact(art: GameArt.chest, text: 'فيها صندوق'),
                          if (done.best > 0) _Fact(art: GameArt.bigTrophy, text: 'رقمك ${done.best}'),
                        ],
                      ),
                    ),
                ],
              ),
            ).animate().fadeIn(duration: 200.ms).scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack, duration: 450.ms),
            Positioned(
              top: -20,
              child: Medal.text(
                '${stop.number}',
                size: 58,
                core: SlabLook.of(color, text: Colors.white),
              ).animate(delay: 200.ms).fadeIn(duration: 120.ms).scale(curve: Curves.easeOutBack),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the games of a stop: its picture, what it is about, and how many
/// challenges of it there are when there is more than one.
class _Waiting extends StatelessWidget {
  const _Waiting(this.game, {required this.times, required this.small});
  final HarbouqGame game;
  final int times;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final high = small ? 46.0 : 62.0;
    return Row(
      spacing: 10,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFE0A32E), width: 2.5),
            boxShadow: const [BoxShadow(color: Color(0x40401A00), offset: Offset(0, 2))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10.5),
            child: Image(
              image: artFor(context, game.asset, high: high),
              width: high * 1.45,
              height: high,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                game.title,
                style: AppText.big.copyWith(fontSize: small ? 19 : 22, height: 1.25, color: AppColors.ink),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  game.tagline,
                  style: AppText.small.copyWith(fontSize: small ? 13 : 14.5, height: 1.25, color: const Color(0xFF7A5A3A)),
                ),
              ),
            ],
          ),
        ),
        if (times > 1) Medal.text('×$times', size: small ? 34 : 42),
      ],
    );
  }
}

/// A number to know before it starts, with its picture.
class _Fact extends StatelessWidget {
  const _Fact({this.art, this.head, required this.text});
  final String? art;

  /// In place of [art].
  final Widget? head;
  final String text;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.violet,
    radius: 15,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(8, 3, 14, 3),
    child: Row(
      spacing: 6,
      children: [
        head ?? ArtImage(art!, width: 26, height: 26),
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

class _LeaveDialog extends StatelessWidget {
  const _LeaveDialog({required this.daily});
  final bool daily;

  @override
  Widget build(BuildContext context) => GameDialog(
    title: 'بتطلع؟',
    text: daily ? 'تحدي اليوم مرة وحدة بس. إذا طلعت، تنحسب نتيجتك لين هنا والباقي غلط.' : 'إذا طلعت، توقف الجولة هنا وتنحسب نتيجتك.',
    art: daily ? GameArt.daily : GameArt.bigCrown,
    choices: [DialogChoice('أكمل', () => Navigator.of(context).pop(false)), DialogChoice.quiet('اطلع', () => Navigator.of(context).pop(true))],
  );
}
