import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/items.dart';
import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../widgets/answer_slab.dart';
import '../../widgets/art_image.dart';
import '../../widgets/big_button.dart';
import '../../widgets/countdown_ring.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_card.dart';
import '../../widgets/slab.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

/// وش قصدي؟: سلّوم talks around a word, and the chest is full. Every clue the
/// player needs, every wrong word and every time the clock runs out takes a
/// part of it over to him.
class RiddleView extends ConsumerStatefulWidget {
  const RiddleView({super.key});

  @override
  ConsumerState<RiddleView> createState() => _RiddleViewState();
}

class _RiddleViewState extends ConsumerState<RiddleView> with SoloTable {
  late final List<RiddleItem> _items = solo.drawRiddles();
  final _timer = CountdownController();

  // New for every riddle: the last one is still on its way out when they come.
  var _chest = GlobalKey(), _pile = GlobalKey();

  late RiddleItem _r;
  late List<String> _words;
  late Map<String, GlobalKey> _keys;
  final _tried = <String>{};

  /// How many parts of the chest are gone, and how many have landed at his.
  int _lost = 0, _landed = 0;
  bool _over = false, _got = false, _urgent = false;

  static const _parts = SoloNumbers.riddlePot ~/ SoloNumbers.riddleStep;
  int get _step => game.marks.length - (_over ? 1 : 0);
  bool get _last => _step == _items.length - 1;
  int get _pot => SoloNumbers.riddlePot - SoloNumbers.riddleStep * _lost;
  int get _shown => _over ? _r.clues.length : (_lost + 1).clamp(1, _r.clues.length);

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _r = _items[game.marks.length];
    _words = [_r.text, ..._r.others]..shuffle();
    _keys = {for (final w in _words) w: GlobalKey()};
    _chest = GlobalKey();
    _pile = GlobalKey();
    _tried.clear();
    _lost = _landed = 0;
    _over = _got = _urgent = false;
    say(SoloLines.riddle, HostMood.cheeky);
    later(700, _timer.start);
  }

  /// A part of the chest goes over to him, and with it comes the next clue.
  void _lose(List<String> lines, HostMood look) {
    setState(() {
      _lost++;
      _urgent = false;
    });
    final from = Juice.centerOf(_chest), to = Juice.centerOf(_pile);
    if (from != null && to != null) Juice.flyText(context, from, '${SoloNumbers.riddleStep}', to: to, color: AppColors.orange);
    later(1050, () {
      Sfx.instance.play(Sound.pop);
      setState(() => _landed++);
    });
    if (_lost == _parts) return _end();
    say(lines, look);
    _timer.start();
  }

  void _hint() {
    if (_over || _lost >= _r.clues.length - 1) return;
    Sfx.instance
      ..play(Sound.flip)
      ..light();
    _lose(SoloLines.more, HostMood.cheeky);
  }

  void _slow() {
    if (!_over) _lose(SoloLines.slow, HostMood.cool);
  }

  void _pick(String word) {
    if (_over || _tried.contains(word)) return;
    if (word == _r.text) {
      _got = true;
      return _end();
    }
    Sfx.instance
      ..play(Sound.wrong)
      ..medium();
    shake.shake(.5);
    _tried.add(word);
    _lose(SoloLines.notThat, HostMood.laughing);
  }

  void _end() {
    _timer.stop();
    setState(() {
      _over = true;
      _urgent = false;
    });
    if (_got) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
      if (Juice.centerOf(_keys[_r.text]!) case final at?) Juice.burst(context, at);
      say(switch (_lost) {
        0 => SoloLines.gotItAtOnce,
        1 => SoloLines.gotIt,
        _ => SoloLines.gotItLate,
      }, _lost == 0 ? HostMood.shocked : HostMood.thumbsUp);
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
      shake.shake();
      say(SoloLines.keptAll, HostMood.celebrating);
    }
    // What is still on its way to his pile lands there first.
    later(_got && _landed == _lost ? 500 : 1150, () {
      final from = Juice.centerOf(_chest), hisFrom = Juice.centerOf(_pile);
      pay(mine: _pot, his: SoloNumbers.riddlePot - _pot, right: _got, from: from, hisFrom: hisFrom);
      setState(() => _paid = true);
    });
  }

  bool _paid = false;

  void _next() => setState(() {
    _paid = false;
    onTheTable(_begin);
  });

  @override
  Widget build(BuildContext context) => table(
    danger: _urgent,
    button: _paid
        ? nextButton(last: _last, onNext: _next, label: 'اللي بعدها')
        : _over
        ? null
        : BigButton(
            key: ValueKey('hint-$_lost'),
            label: 'تلميح ثاني (-${SoloNumbers.riddleStep})',
            sign: GameArt.bulb,
            height: 58,
            onPressed: _lost < _r.clues.length - 1 ? _hint : null,
          ),
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: a.drive(Tween(begin: const Offset(-.12, 0), end: Offset.zero)),
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(_r.id),
        children: [
          Expanded(child: _card()),
          SizedBox(height: fitted(context, 18, 24)),
          _wordsGrid(),
          const SizedBox(height: 4),
        ],
      ),
    ),
  );

  Widget _card() => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 34),
        child: TopicCard(
          color: SoloRound.riddle.color,
          label: SoloRound.riddle.label,
          artHigh: 86,
          picture: _Chest(key: _chest, pot: _paid ? 0 : _pot),
          clock: 90,
          padding: const EdgeInsets.fromLTRB(10, 12, 12, 14),
          child: Column(
            children: [
              for (var i = 0; i < _r.clues.length; i++)
                Expanded(
                  child: _Clue(place: i, text: i < _shown ? _r.clues[i] : null, fresh: i == _shown - 1 && !_over),
                ),
            ],
          ),
        ),
      ),
      CountdownRing(
        controller: _timer,
        seconds: solo.mind.patience,
        onTimeUp: _slow,
        size: 82,
        onSecond: (left) {
          final urgent = left <= 5 && left > 0;
          if (urgent != _urgent) setState(() => _urgent = urgent);
        },
      ),
      PositionedDirectional(
        key: _pile,
        bottom: -13,
        start: -4,
        child: _Pile(game: game, amount: _paid ? 0 : _landed * SoloNumbers.riddleStep, mood: mood),
      ),
    ],
  );

  Widget _wordsGrid() => Column(
    spacing: 14,
    children: [
      for (var r = 0; r < _words.length; r += 3)
        SizedBox(
          height: fitted(context, 54, 62),
          child: Row(
            spacing: 12,
            children: [
              for (final w in _words.skip(r).take(3))
                Expanded(
                  child: AnswerSlab(key: _keys[w], text: w, size: 23, state: _stateOf(w), onTap: () => _pick(w)),
                ),
            ],
          ),
        ).animate(delay: (240 + 90 * r ~/ 3).ms).fadeIn(duration: 200.ms).slideY(begin: .4, curve: Curves.easeOutBack, duration: 380.ms),
    ],
  );

  AnswerState _stateOf(String w) => _tried.contains(w)
      ? AnswerState.wrong
      : !_over
      ? AnswerState.open
      : w == _r.text
      ? AnswerState.right
      : AnswerState.passed;
}

/// One of the clues, or its place.
class _Clue extends StatelessWidget {
  const _Clue({required this.place, required this.text, required this.fresh});
  final int place;
  final String? text;

  /// The last one that came.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final said = text;
    return Row(
      spacing: 10,
      children: [
        Medal.text(
          '${place + 1}',
          size: 28,
          look: said == null
              ? const SlabLook(light: Color(0xFFE9D7B4), face: Color(0xFFDCC49A), side: Color(0xFFB79A6B), text: Color(0xFF9C8156))
              : SlabLook.gold,
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: said == null
                ? Container(
                    height: 9,
                    width: const [210.0, 170.0, 230.0, 190.0][place % 4],
                    decoration: BoxDecoration(color: const Color(0x2E8A5A20), borderRadius: BorderRadius.circular(5)),
                  )
                : _Said(
                    said,
                    bold: fresh,
                  ).animate(key: ValueKey('clue-$place')).fadeIn(duration: 160.ms).slideX(begin: .12, curve: Curves.easeOutBack, duration: 380.ms),
          ),
        ),
      ],
    );
  }
}

class _Said extends StatelessWidget {
  const _Said(this.text, {required this.bold});
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) {
      // Two lines where that keeps the letters bigger.
      final style = AppText.question.copyWith(fontSize: 21, height: 1.22, color: AppColors.ink.withValues(alpha: bold ? 1 : .78));
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: room.maxHeight),
        child: ShrinkToFit(
          child: Text(text, style: style, textAlign: TextAlign.start),
        ),
      );
    },
  );
}

/// The chest with what is left in it.
class _Chest extends StatelessWidget {
  const _Chest({super.key, required this.pot});
  final int pot;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.bottomCenter,
    children: [
      ArtImage(pot == 0 ? GameArt.chestBox : GameArt.chest, height: 86),
      Positioned(
        bottom: -8,
        child: Slab(
          look: pot == 0 ? SlabLook.off : SlabLook.gold,
          radius: 14,
          depth: 3,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: pot.toDouble()),
            duration: const Duration(milliseconds: 420),
            builder: (_, now, _) =>
                Text('${now.round()}', style: AppText.big.copyWith(fontSize: 22, height: 1.3, color: pot == 0 ? SlabLook.off.text : AppColors.ink)),
          ),
        ).animate(key: ValueKey(pot)).scale(begin: const Offset(1.3, 1.3), duration: 260.ms, curve: Curves.easeOutBack),
      ),
    ],
  );
}

/// What he has taken out of it.
class _Pile extends StatelessWidget {
  const _Pile({required this.game, required this.amount, required this.mood});
  final SoloState game;
  final int amount;
  final HostMood mood;

  @override
  Widget build(BuildContext context) => Slab(
    look: Side.him.look,
    radius: 18,
    depth: 3,
    padding: const EdgeInsetsDirectional.fromSTEB(3, 1, 12, 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        SideFace(game, Side.him, size: 30),
        Text('$amount', style: AppText.big.copyWith(fontSize: 21, height: 1.3, color: Colors.white)),
      ],
    ),
  ).animate(key: ValueKey(amount)).scale(begin: Offset(amount == 0 ? 1 : 1.25, amount == 0 ? 1 : 1.25), duration: 280.ms, curve: Curves.easeOutBack);
}
