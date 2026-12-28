import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/show_time.dart';
import '../../host/host_lines.dart';
import '../round_widgets.dart';
import 'duel_arena.dart';
import 'duel_intro.dart';
import 'duel_lines.dart';
import 'duel_result.dart';
import 'split_field.dart';

enum _Stage { intro, countdown, fight, result }

/// ⚔️ الثأر: the two closest players face off over one question, the phone
/// flat between them. Each has their own half of the screen; the first right
/// answer takes [PartyNumbers.duelPoints] from the other, and a
/// wrong one locks that half.
///
/// One lightning runs through all of it. It strikes down between the two on
/// the board, turns to part the screen for the question, and in the end the
/// winner's color pushes it off the screen.
class DuelView extends ConsumerStatefulWidget {
  const DuelView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<DuelView> createState() => _DuelViewState();
}

class _DuelViewState extends ConsumerState<DuelView> with SingleTickerProviderStateMixin, PausableState {
  _Stage _stage = _Stage.intro;
  late final (Player, Player) _pair = widget.game.duel!;

  /// What they have before anyone answers.
  late final (int, int) _had = (widget.game.scoreOf(_pair.$1), widget.game.scoreOf(_pair.$2));
  late final TriviaQuestion _q = TriviaQuestion.of(widget.game.trivia!);
  final _locked = <int>{};
  final _picked = <int, int>{};
  Player? _winner;
  bool _over = false;
  int _left = PartyNumbers.duelSeconds;
  Timer? _clock;
  Timer? _toResult;
  late String _line = HostLines.pick(DuelLines.intro);

  /// The board opens: in milliseconds.
  late final AnimationController _opening = AnimationController(
    vsync: this,
    upperBound: DuelIntro.all.toDouble(),
    duration: const Duration(milliseconds: DuelIntro.all),
  )..addListener(() => _cues.at(_opening.value));

  final _cues = Cues([
    (SplitField.starts.round(), () => Sfx.instance.play(Sound.whoosh)),
    (
      SplitField.meets.round(),
      () => Sfx.instance
        ..play(Sound.thunder)
        ..heavy(),
    ),
    (
      DuelIntro.stamped,
      () => Sfx.instance
        ..play(Sound.stamp)
        ..medium(),
    ),
  ]);
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      _opening.value = _opening.upperBound;
    } else {
      _opening.forward();
    }
  }

  @override
  void dispose() {
    _opening.dispose();
    _clock?.cancel();
    _toResult?.cancel();
    super.dispose();
  }

  void _ready() {
    if (_stage != _Stage.intro) return;
    Sfx.instance.play(Sound.whoosh);
    _cues.skipTo(double.infinity);
    _opening.value = _opening.upperBound;
    setState(() => _stage = _Stage.countdown);
  }

  void _fight() {
    setState(() => _stage = _Stage.fight);
    release();
  }

  @override
  void release() => _clock = Timer.periodic(const Duration(seconds: 1), (t) {
    if (_over) return t.cancel();
    setState(() => _left--);
    if (_left <= 5 && _left > 0) Sfx.instance.play(Sound.tickUrgent);
    if (_left <= 0) {
      Sfx.instance.play(Sound.timeup);
      _end(null);
    }
  });

  @override
  bool get running => _clock?.isActive ?? false;
  @override
  void hold() => _clock?.cancel();

  void _answer(Player p, int option) {
    if (_stage != _Stage.fight || _over || _locked.contains(p.id)) return;
    setState(() => _picked[p.id] = option);
    if (option == _q.answer) {
      Sfx.instance
        ..play(Sound.correct)
        ..heavy();
      _end(p);
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..medium();
      setState(() => _locked.add(p.id));
      if (_locked.length == 2) _end(null);
    }
  }

  /// What it costs the other one: nobody goes below zero.
  int get _lost => min(PartyNumbers.duelPoints, _winner == _pair.$1 ? _had.$2 : _had.$1);

  void _end(Player? winner) {
    if (_over) return;
    _clock?.cancel();
    ref.read(gameProvider.notifier).recordDuel(winner);
    setState(() {
      _over = true;
      _winner = winner;
      _line = winner == null ? HostLines.pick(DuelLines.none) : HostLines.pick(_lost > 0 ? DuelLines.took : DuelLines.win, winner.name);
    });
    // Let both see the right answer before the result.
    _toResult = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _stage = _Stage.result);
    });
  }

  /// The color of someone's half: it goes out when they are locked, and in the
  /// end when it is not theirs.
  Color _color(Player p) => _locked.contains(p.id) || (_over && _winner == null) ? Color.lerp(p.color, const Color(0xFF5B5470), .86)! : p.color;

  SplitPose _pose(Size size, EdgeInsets edges) {
    final (a, b) = _pair;
    if (_stage == _Stage.intro) return DuelIntro.board(size, edges, first: a.color, second: b.color);
    final middle = Offset(size.width / 2, edges.top + (size.height - edges.vertical) / 2);
    final arena = SplitPose(middle: middle, angle: 0, floor: size.height + 60, first: _color(a), second: _color(b));
    if (_stage != _Stage.result) return arena;
    // Nobody: both leave. Otherwise the winner's color takes the screen.
    if (_winner == null) return arena.copyWith(apart: size.height * .62);
    return arena.copyWith(middle: Offset(middle.dx, _winner == a ? size.height + 80 : -80));
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context), size = MediaQuery.sizeOf(context), edges = MediaQuery.viewPaddingOf(context);
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.stage,
        veil: SceneVeil.soft,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SplitField(
              pose: _pose(size, edges),
              opening: _opening,
              stands: _switch(
                _stage == _Stage.intro ? DuelFighters(pair: _pair, pose: _pose(size, edges), clock: _opening) : const SizedBox(),
                key: _stage == _Stage.intro,
              ),
              duration: Duration(milliseconds: still ? 1 : 480),
              curve: _stage == _Stage.result ? Curves.easeInCubic : Curves.easeInOutCubic,
            ),
            _switch(_content(size, edges), key: _stage == _Stage.countdown ? _Stage.fight : _stage),
            _Flash(clock: _opening),
          ],
        ),
      ),
    );
  }

  /// What was there is gone before the next comes: the lightning moves between.
  Widget _switch(Widget child, {required Object key}) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 320),
    switchOutCurve: const Interval(.55, 1),
    switchInCurve: const Interval(.45, 1),
    layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
    child: KeyedSubtree(key: ValueKey(key), child: child),
  );

  Widget _content(Size size, EdgeInsets edges) => switch (_stage) {
    _Stage.intro => DuelIntro(pair: _pair, scores: _had, pose: _pose(size, edges), clock: _opening, line: _line, onReady: _ready),
    _Stage.countdown => CountdownSplash(onDone: _fight, builder: (_, n) => _arena(n)),
    _Stage.fight => _arena(null),
    _Stage.result => DuelResult(
      pair: _pair,
      winner: _winner,
      won: PartyNumbers.duelPoints,
      lost: _lost,
      answer: _q.options[_q.answer],
      line: _line,
      onNext: () => ref.read(gameProvider.notifier).nextRound(),
    ),
  };

  Widget _arena(int? count) =>
      DuelArena(pair: _pair, question: _q, left: _left, count: count, picked: _picked, locked: _locked, over: _over, winner: _winner, onAnswer: _answer);
}

/// The light of the lightning, when the two halves meet.
class _Flash extends StatelessWidget {
  const _Flash({required this.clock});
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: clock,
      builder: (_, _) {
        final t = clock.value, light = t < SplitField.meets ? 0.0 : .85 * (1 - span(t, SplitField.meets, SplitField.meets + 260, Curves.easeOut));
        return light <= 0 ? const SizedBox.shrink() : ColoredBox(color: Colors.white.withValues(alpha: light));
      },
    ),
  );
}
