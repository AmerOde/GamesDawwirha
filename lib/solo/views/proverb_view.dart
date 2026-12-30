import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/content_file.dart';
import '../../content/items.dart';
import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../widgets/category_look.dart';
import '../../widgets/countdown_ring.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/show_card.dart';
import '../../widgets/slab.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

/// كمّل المثل for one: the end of the proverb lies there in pieces, with words
/// among them that belong to other proverbs. سلّوم puts his together too.
class SoloProverbView extends ConsumerStatefulWidget {
  const SoloProverbView({super.key});

  @override
  ConsumerState<SoloProverbView> createState() => _SoloProverbViewState();
}

/// A word on the table. The same word can lie there twice.
typedef _Piece = ({String word, GlobalKey key});

class _SoloProverbViewState extends ConsumerState<SoloProverbView> with SoloTable {
  late final List<ProverbItem> _items = solo.drawProverbs();
  final _timer = CountdownController();

  // New for every proverb: the last one is still on its way out when it comes.
  var _card = GlobalKey();

  late ProverbItem _p;
  late List<String> _end;
  late List<_Piece> _pieces;

  /// The pieces that lie in their places, and those that belong nowhere here.
  final _laid = <_Piece>[];
  final _strays = <_Piece>{};
  int _slips = 0;
  _Piece? _slipped;

  late ({bool right, double after}) _his;
  int _hisWords = 0;
  bool _over = false, _paid = false, _urgent = false;

  int get _step => game.marks.length - (_paid ? 1 : 0);
  bool get _last => _step == _items.length - 1;
  bool get _hisIn => _hisWords == _end.length;
  bool get _whole => _laid.length == _end.length;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _p = _items[game.marks.length];
    _end = _p.end.split(' ');
    final words = [..._end, ...solo.strayWords(_p, max(3, 6 - _end.length))]..shuffle();
    _pieces = [for (final w in words) (word: w, key: GlobalKey())];
    _card = GlobalKey();
    _laid.clear();
    _strays.clear();
    _slipped = null;
    _slips = _hisWords = 0;
    _over = _paid = _urgent = false;
    _his = solo.mind.proverb(lead: game.lead, seconds: SoloNumbers.proverbSeconds);
    say(SoloLines.proverb, HostMood.thinking);
    later(650, _timer.start);
  }

  void _second(int left) {
    final urgent = left <= 5 && left > 0;
    if (urgent != _urgent) setState(() => _urgent = urgent);
    if (_over || _hisIn) return;
    final words = min(_end.length, (_end.length * _timer.elapsedMs / 1000 / _his.after).floor());
    if (words == _hisWords) return;
    setState(() => _hisWords = words);
    if (!_hisIn) return;
    Sfx.instance
      ..play(Sound.stamp)
      ..light();
    say(SoloLines.proverbDone, HostMood.cheeky);
  }

  void _lay(_Piece piece) {
    if (_over || !_timer.running) return;
    if (plain(piece.word) == plain(_end[_laid.length])) {
      Sfx.instance
        ..play(Sound.pop)
        ..light();
      setState(() => _laid.add(piece));
      if (_whole) _finish();
      return;
    }
    Sfx.instance
      ..play(Sound.wrong)
      ..medium();
    if (Juice.centerOf(piece.key) case final at?) Juice.flyText(context, at, '-${SoloNumbers.proverbSlip}', color: AppColors.coral);
    setState(() {
      _slips++;
      _slipped = piece;
      if (!_end.any((w) => plain(w) == plain(piece.word))) _strays.add(piece);
    });
    say(SoloLines.proverbSlip, HostMood.laughing);
  }

  void _finish() {
    if (_over) return;
    final left = _timer.secondsLeft;
    _timer.stop();
    setState(() {
      _over = true;
      _urgent = false;
      _hisWords = _end.length;
    });
    const all = SoloNumbers.proverbPoints, each = SoloNumbers.proverbPerSecond, slip = SoloNumbers.proverbSlip;
    final mine = _whole ? max(slip, all + each * left - slip * _slips) : 0;
    final his = _his.right ? all + each * (SoloNumbers.proverbSeconds - _his.after).floor() : 0;
    later(_whole ? 500 : 900, () {
      final from = Juice.centerOf(_card);
      pay(mine: mine, his: his, right: _whole, from: from, hisFrom: from);
      setState(() => _paid = true);
      if (_whole) {
        Sfx.instance
          ..play(Sound.correct)
          ..medium();
      } else {
        Sfx.instance
          ..play(Sound.wrong)
          ..heavy();
        shake.shake();
      }
      if (!_his.right) {
        final other = _items.firstWhere((p) => p != _p).end;
        tell('أنا كمّلته: «${_p.start.replaceAll('…', '')} $other» 🙈', HostMood.puzzled);
      } else {
        say(_whole ? SoloLines.both : SoloLines.onlyMe, _whole ? HostMood.thumbsUp : HostMood.celebrating);
      }
      later(_his.right ? 2300 : 3200, () => tell('📖 ${_p.meaning}', HostMood.pointing));
    });
  }

  void _next() => setState(() => onTheTable(_begin));

  @override
  Widget build(BuildContext context) => table(
    danger: _urgent,
    ready: {if (_whole) Side.me, if (_hisIn) Side.him},
    button: _paid ? nextButton(last: _last, onNext: _next, label: 'المثل الجاي') : null,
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
        key: ValueKey(_p.id),
        children: [
          Flexible(flex: 6, child: _theCard()),
          SizedBox(height: fitted(context, 20, 28)),
          Flexible(flex: 5, child: _table()),
        ],
      ),
    ),
  );

  Widget _theCard() {
    final color = CategoryLook.of(_p.region).color;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 34),
          child: TopicCard(
            color: color,
            label: CategoryLook.nameIn(_p.regionLabel),
            art: GameArt.proverb,
            artHigh: 74,
            clock: 90,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
            child: Middle(
              children: [
                Text(_p.start, style: AppText.question.copyWith(fontSize: 28, height: 1.35), textAlign: TextAlign.center),
                const SizedBox(height: 10),
                Wrap(
                  key: _card,
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (var i = 0; i < _end.length; i++) _place(i, color)],
                ),
              ],
            ),
          ),
        ),
        CountdownRing(controller: _timer, seconds: SoloNumbers.proverbSeconds, onTimeUp: _finish, size: 82, onSecond: _second),
        PositionedDirectional(
          bottom: -13,
          start: -4,
          child: _HisHand(game: game, count: _end.length, done: _hisWords, right: _paid ? _his.right : null),
        ),
      ],
    );
  }

  /// The place of the word [i]: empty, with the word, or with what should have
  /// been there.
  Widget _place(int i, Color color) {
    final laid = i < _laid.length, next = i == _laid.length && !_over, missed = _over && !laid;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
      decoration: BoxDecoration(
        color: laid ? color.withValues(alpha: .14) : color.withValues(alpha: next ? .1 : .05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: missed ? AppColors.coral : color.withValues(alpha: laid || next ? .75 : .3), width: 2.5),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keeps the place of its word, whatever is seen of it.
          Visibility.maintain(visible: false, child: _word(_end[i], color)),
          if (laid || missed)
            _word(_end[i], missed ? AppColors.coral : color)
                .animate(key: ValueKey('laid-$i-$missed'), delay: (missed ? 140 * (i - _laid.length) : 0).ms)
                .fadeIn(duration: 90.ms)
                .scale(begin: const Offset(1.5, 1.5), curve: Curves.easeOutBack, duration: 320.ms)
          else
            Text(
              '؟',
              style: AppText.logo.copyWith(fontSize: 26, height: 1.3, color: color.withValues(alpha: next ? .8 : .3)),
            ),
        ],
      ),
    );
  }

  Widget _word(String word, Color color) => Text(word, style: AppText.logo.copyWith(fontSize: 31, height: 1.4, color: color));

  /// The words to pick from.
  Widget _table() => Middle(
    alignment: const Alignment(0, -.3),
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 11,
        runSpacing: 13,
        children: [
          for (final (i, piece) in _pieces.indexed)
            _tile(piece).animate(delay: (260 + 45 * i).ms).fadeIn(duration: 140.ms).scaleXY(begin: .7, end: 1, duration: 320.ms, curve: Curves.easeOutBack),
        ],
      ),
    ],
  );

  Widget _tile(_Piece piece) {
    final gone = _laid.contains(piece), stray = _strays.contains(piece);
    final tile = AnimatedOpacity(
      opacity: gone ? 0 : (_over || stray ? .55 : 1),
      duration: const Duration(milliseconds: 180),
      child: PressSlab(
        key: piece.key,
        quiet: true,
        onTap: gone || stray || _over ? null : () => _lay(piece),
        look: stray ? SlabLook.wrong : SlabLook.violet,
        radius: 17,
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 5),
        child: Text(piece.word, style: AppText.button.copyWith(fontSize: 25, height: 1.45, color: Colors.white)),
      ),
    );
    return piece == _slipped ? tile.animate(key: ValueKey('slip-$_slips')).shakeX(hz: 7, amount: 6, duration: 420.ms) : tile;
  }
}

/// How far he is with his: a light for every word, and at the end whether it
/// was right.
class _HisHand extends StatelessWidget {
  const _HisHand({required this.game, required this.count, required this.done, this.right});
  final SoloState game;
  final int count, done;
  final bool? right;

  @override
  Widget build(BuildContext context) => Slab(
    look: right == false ? SlabLook.wrong : Side.him.look,
    radius: 18,
    depth: 3,
    padding: const EdgeInsetsDirectional.fromSTEB(3, 1, 11, 1),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        SideFace(game, Side.him, size: 30),
        if (right case final right?)
          Icon(
            right ? Icons.check_rounded : Icons.close_rounded,
            size: 26,
            color: Colors.white,
          ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 600.ms)
        else
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              width: i < done ? 17 : 13,
              height: i < done ? 17 : 13,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? AppColors.gold : Colors.black.withValues(alpha: .28),
                border: Border.all(color: Colors.white.withValues(alpha: i < done ? .95 : .4), width: 2),
              ),
            ),
      ],
    ),
  );
}
