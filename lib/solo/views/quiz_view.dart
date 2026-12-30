import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/items.dart';
import '../../content/release/content_control.dart';
import '../../core/clip_player.dart';
import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/trivia/trivia_turn_view.dart' show ReplayButton;
import '../../widgets/answer_slab.dart';
import '../../widgets/art_image.dart';
import '../../widgets/category_look.dart';
import '../../widgets/countdown_ring.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../rival.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

enum _At { picking, asking, locked, shown }

/// تحدي المعلومات against سلّوم: one of the two picks the question, both
/// answer it at the same time, and whoever is right and quicker gets more.
/// تحدي اللهجات is the same with a clip for a question, and nothing to pick.
class QuizView extends ConsumerStatefulWidget {
  const QuizView({super.key});

  @override
  ConsumerState<QuizView> createState() => _QuizViewState();
}

class _QuizViewState extends ConsumerState<QuizView> with SoloTable {
  late final bool _spoken = game.round == SoloRound.dialect;
  late final List<TriviaItem> _clips = _spoken ? solo.drawDialects() : const [];
  final _clip = ClipPlayer();
  final _timer = CountdownController();
  final _rnd = Random();

  _At _at = _At.picking;
  late (TriviaItem, TriviaItem) _offers;
  TriviaItem? _q;
  List<String> _options = const [];
  Map<String, GlobalKey> _keys = const {};

  /// What he will say, what he has said, and what the player has.
  late ({bool right, double after}) _his;
  bool _hisIn = false;
  String? _hisPick, _pick;
  int? _left;
  bool _urgent = false;

  int get _step => game.marks.length - (_at == _At.shown ? 1 : 0);
  bool get _last => _step == game.round.steps - 1;
  bool get _golden => !_spoken && _last;

  /// Who picks the question of this step.
  Side get _picker => _step.isEven ? Side.me : Side.him;
  bool get _listen => _q?.audio != null && !Sfx.instance.muted;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _clip.dispose();
    super.dispose();
  }

  void _begin() {
    _at = _At.picking;
    _q = null;
    _pick = _hisPick = _left = null;
    _hisIn = _urgent = false;
    if (_spoken) return _ask(_clips[_step]);
    _offers = solo.offers(golden: _golden);
    if (_golden) {
      say(SoloLines.golden, HostMood.announcing);
      Sfx.instance.play(Sound.drumroll);
    } else if (_picker == Side.me) {
      say(SoloLines.pickOne, game.form.mood);
    }
    if (_picker == Side.him) {
      if (!_golden) tell('هممم… أي واحد آخذ؟', HostMood.thinking);
      later(1500, () {
        final q = solo.mind.choose(_offers.$1, _offers.$2);
        say(RivalMind.gripOn(q.category) == Grip.strong ? SoloLines.iPickStrong : SoloLines.iPick, HostMood.pointing);
        _take(q, wait: 1100);
      });
    }
  }

  /// [q] is the one: its card lights up, and then it is asked.
  void _take(TriviaItem q, {int wait = 420}) {
    if (_q != null) return;
    Sfx.instance
      ..stop(Sound.drumroll)
      ..play(Sound.pop)
      ..medium();
    setState(() => _q = solo.take(q));
    later(wait, () => _ask(q));
  }

  void _ask(TriviaItem q) {
    Sfx.instance.play(Sound.whoosh);
    setState(() {
      _q = q;
      _at = _At.asking;
      _options = [q.answer, ...q.wrong]..shuffle(_rnd);
      _keys = {for (final o in _options) o: GlobalKey()};
      _his = solo.mind.answer(level: q.level, topic: q.category, lead: game.lead, seconds: game.seconds);
    });
    if (_spoken) {
      say(SoloLines.listen, HostMood.thinking);
    } else {
      tell('…', HostMood.thinking);
    }
    // The card has to be there before anyone can read it.
    later(520, () {
      if (_listen) _clip.play(ref.read(contentProvider), q.audio!);
      _timer.start();
    });
  }

  void _second(int left) {
    final urgent = left <= 5 && left > 0;
    if (urgent != _urgent) setState(() => _urgent = urgent);
    if (!_hisIn && _at == _At.asking && _timer.elapsedMs >= _his.after * 1000) {
      _heIsDone();
      say(SoloLines.first, HostMood.cheeky);
    }
  }

  void _heIsDone() {
    Sfx.instance
      ..play(Sound.stamp)
      ..light();
    setState(() => _hisIn = true);
  }

  void _answer(String option) {
    if (_at != _At.asking || !_timer.running) return;
    _timer.stop();
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    setState(() {
      _pick = option;
      _left = _timer.secondsLeft;
      _at = _At.locked;
      _urgent = false;
    });
    if (!_hisIn) later(420, _heIsDone);
    later(_hisIn ? 620 : 980, _show);
  }

  void _timeUp() {
    if (_at != _At.asking) return;
    setState(() {
      _at = _At.locked;
      _urgent = false;
      _hisIn = true;
    });
    later(500, _show);
  }

  int _worth({required bool right, required int left}) =>
      right ? (SoloNumbers.quizPoints[_q!.level - 1] + SoloNumbers.quizPerSecond * left) * (_golden ? SoloNumbers.goldenTimes : 1) : 0;

  /// Both have said something: now it is seen what is right.
  void _show() {
    final q = _q!, right = _pick == q.answer;
    final others = [...q.wrong]..shuffle(_rnd);
    final hisPick = _his.right ? q.answer : others.first;
    final mine = _worth(right: right, left: _left ?? 0), his = _worth(right: _his.right, left: (game.seconds - _his.after).floor());
    setState(() {
      _hisPick = hisPick;
      _at = _At.shown;
    });
    final from = _pick == null ? null : Juice.centerOf(_keys[_pick]!), hisFrom = Juice.centerOf(_keys[hisPick]!);
    pay(mine: mine, his: his, right: right, from: from, hisFrom: hisFrom);
    if (right) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
      shake.shake(_pick == null ? .7 : 1);
    }
    if (q.religious) {
      say(right || _his.right ? SoloLines.gentleRight : SoloLines.gentleWrong, HostMood.normal);
    } else if (_pick == null) {
      say(SoloLines.timeUp, _his.right ? HostMood.cool : HostMood.puzzled);
    } else {
      switch ((right, _his.right)) {
        case (true, true):
          say(SoloLines.both, HostMood.thumbsUp);
        case (true, false):
          say(SoloLines.onlyYou, HostMood.facepalm);
        case (false, true):
          say(SoloLines.onlyMe, HostMood.celebrating);
        case (false, false):
          say(SoloLines.nobody, HostMood.laughing);
      }
    }
    if (q.fact case final fact?) {
      later(2300, () => tell(_spoken ? '📖 $fact' : '💡 تعرف؟ $fact', HostMood.pointing));
    }
  }

  void _next() => setState(() => onTheTable(_begin));

  @override
  Widget build(BuildContext context) {
    final picking = _at == _At.picking;
    return table(
      danger: _urgent && _at == _At.asking,
      ready: {if (_pick != null) Side.me, if (_hisIn) Side.him},
      button: _at == _At.shown ? nextButton(last: _last, onNext: _next, label: _spoken ? 'اللي بعدها' : 'اللي بعده') : null,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a.drive(CurveTween(curve: const Interval(0, .6))),
          child: ScaleTransition(
            scale: a.drive(Tween(begin: .86, end: 1.0).chain(CurveTween(curve: Curves.easeOutBack))),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey('$_step-$picking'), child: picking ? _pickOne() : _question()),
      ),
    );
  }

  // Which question -------------------------------------------------------

  Widget _pickOne() {
    final (a, b) = _offers;
    return Column(
      children: [
        SizedBox(height: fitted(context, 8, 16)),
        if (_golden)
          const ScreenTitle(
            'السؤال الذهبي • دبل',
            art: GameArt.star,
            size: 32,
          ).restless((x) => x.scaleXY(begin: 1, end: 1.05, duration: 700.ms, curve: Curves.easeInOut))
        else
          ShowTitle.cream(_picker == Side.me ? 'اختار سؤالك' : 'سلّوم يختار…', size: 34),
        SizedBox(height: fitted(context, 8, 16)),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 330),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, q) in [a, b].indexed) ...[
                    if (i > 0) const SizedBox(width: 14),
                    Expanded(
                      child: _Offer(
                        q,
                        golden: _golden,
                        times: _golden ? SoloNumbers.goldenTimes : 1,
                        state: _q == null ? AnswerState.open : (_q == q ? AnswerState.picked : AnswerState.passed),
                        onTap: _picker == Side.me ? () => _take(q) : null,
                      ).animate(delay: (90 * i).ms).fadeIn(duration: 200.ms).slideY(begin: .25, curve: Curves.easeOutBack, duration: 420.ms),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  // The question ---------------------------------------------------------

  Widget _question() => Column(
    children: [
      SizedBox(height: fitted(context, 0, 6)),
      _card(),
      SizedBox(height: fitted(context, 16, 24)),
      Expanded(
        child: AnswerGrid(
          count: _options.length,
          slab: (i) {
            final o = _options[i];
            return Stack(
              key: _keys[o],
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                AnswerSlab(text: o, place: i, state: _stateOf(o), onTap: () => _answer(o)),
                PositionedDirectional(
                  end: -8,
                  bottom: -9,
                  child: IgnorePointer(
                    child: Row(
                      spacing: 2,
                      children: [
                        for (final side in Side.values)
                          if (_at == _At.shown && (side == Side.me ? _pick : _hisPick) == o)
                            SideFace(
                              game,
                              side,
                              size: 36,
                            ).animate(delay: (side == Side.me ? 0 : 120).ms).scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 700.ms),
                      ],
                    ),
                  ),
                ),
              ],
            ).animate(delay: (70 * i + 200).ms).fadeIn(duration: 180.ms).scaleXY(begin: .86, end: 1, duration: 320.ms, curve: Curves.easeOutBack);
          },
        ),
      ),
      const SizedBox(height: 6),
    ],
  );

  AnswerState _stateOf(String o) => switch (_at) {
    _At.shown when o == _q!.answer => AnswerState.right,
    _At.shown when o == _pick || o == _hisPick => AnswerState.wrong,
    _At.shown => AnswerState.passed,
    _At.locked when o == _pick => AnswerState.picked,
    _At.locked => AnswerState.passed,
    _ => AnswerState.open,
  };

  Widget _card() {
    final q = _q!, look = CategoryLook.of(q.category), color = _golden ? _goldenColor : look.color;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        if (_golden) const Positioned.fill(child: OverflowBox(maxWidth: 540, maxHeight: 540, child: SunRays(size: 540))),
        Padding(
          padding: const EdgeInsets.only(top: 38),
          child: SizedBox(
            height: fitted(context, 204, 252),
            child: TopicCard(
              color: color,
              label: CategoryLook.nameIn(q.categoryLabel),
              art: look.art,
              clock: 92,
              child: Middle(
                children: [
                  if (_listen && _at != _At.shown)
                    ReplayButton(onTap: () => _clip.play(ref.read(contentProvider), q.audio!))
                  else ...[
                    if (_spoken) Text('من وين هاللهجة؟', style: AppText.small.copyWith(color: SlabLook.deep(color, .8))),
                    Text(q.text, style: AppText.question.copyWith(fontSize: 29, height: 1.4), textAlign: TextAlign.center),
                  ],
                ],
              ),
            ),
          ),
        ),
        CountdownRing(controller: _timer, seconds: game.seconds, onTimeUp: _timeUp, size: 86, onSecond: _second),
        PositionedDirectional(bottom: -11, start: -4, child: _Worth(points: SoloNumbers.quizPoints[q.level - 1] * (_golden ? SoloNumbers.goldenTimes : 1))),
        if (_at == _At.shown && _pick == null)
          Positioned(
            top: 24,
            child: Transform.rotate(
              angle: -.08,
              child: const InkStamp('خلص الوقت!', size: 28),
            ).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 380.ms).fadeIn(),
          ),
      ],
    );
  }
}

const _goldenColor = Color(0xFFE59A14);

/// What a question is worth before the seconds.
class _Worth extends StatelessWidget {
  const _Worth({required this.points, this.big = false});
  final int points;
  final bool big;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.gold,
    radius: big ? 16 : 14,
    depth: 3,
    padding: EdgeInsets.symmetric(horizontal: big ? 14 : 10),
    child: Text(
      '+$points',
      textDirection: TextDirection.ltr,
      style: AppText.big.copyWith(fontSize: big ? 25 : 20, height: 1.3, color: AppColors.ink),
    ),
  );
}

/// A question that can be picked: what it is about, how hard it is and what it
/// is worth, and how well سلّوم knows about it.
class _Offer extends StatelessWidget {
  const _Offer(this.question, {required this.golden, required this.times, required this.state, this.onTap});
  final TriviaItem question;
  final bool golden;
  final int times;
  final AnswerState state;
  final VoidCallback? onTap;

  static const _hard = {1: 'سهل', 2: 'وسط', 3: 'صعب'};

  @override
  Widget build(BuildContext context) {
    final look = CategoryLook.of(question.category), color = golden ? _goldenColor : look.color;
    final on = state == AnswerState.picked, passed = state == AnswerState.passed;
    final (grip, words, light) = switch (RivalMind.gripOn(question.category)) {
      Grip.strong => (HostMood.cool, 'ملعبي 😎', AppColors.coral),
      Grip.usual => (HostMood.normal, 'أعرف شوي', AppColors.cream),
      Grip.weak => (HostMood.facepalm, 'مو ملعبي', const Color(0xFF7DF3CF)),
    };
    return AnimatedScale(
      scale: on ? 1.05 : (passed ? .9 : 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      child: AnimatedOpacity(
        opacity: passed ? .45 : 1,
        duration: const Duration(milliseconds: 220),
        child: PressSlab(
          onTap: state == AnswerState.open ? onTap : null,
          look: SlabLook.of(color, text: Colors.white),
          rim: on ? AppColors.gold : null,
          radius: 26,
          depth: 9,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: LayoutBuilder(
            builder: (_, room) => Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ArtImage(look.art, height: min(96, room.maxHeight * .32)),
                FittedBox(fit: BoxFit.scaleDown, child: ShowTitle.cream(CategoryLook.nameIn(question.categoryLabel), size: 29)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    spacing: 7,
                    children: [
                      for (var i = 1; i <= 3; i++)
                        Icon(Icons.star_rounded, size: 21, color: i <= question.level ? AppColors.gold : Colors.black.withValues(alpha: .28)),
                      Text(_hard[question.level]!, style: AppText.button.copyWith(fontSize: 17, color: Colors.white)),
                    ],
                  ),
                ),
                _Worth(points: SoloNumbers.quizPoints[question.level - 1] * times, big: true),
                Slab(
                  look: SlabLook.night,
                  radius: 17,
                  depth: 3,
                  shadow: false,
                  rim: light.withValues(alpha: .7),
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 1, 10, 1),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        SizedBox.square(
                          dimension: 30,
                          child: Image(image: artFor(context, grip.asset, high: 30), fit: BoxFit.contain),
                        ),
                        Text(words, style: AppText.small.copyWith(fontSize: 15.5, color: light)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
