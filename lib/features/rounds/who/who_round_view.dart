import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/round_progress.dart';
import '../../../widgets/show_card.dart';
import '../../../widgets/show_title.dart';
import '../../game/pass_phone_view.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'vote_chest.dart';
import 'who_front_page.dart';
import 'who_lines.dart';
import 'who_round.dart';
import 'who_show.dart';

enum _Stage { question, handOff, vote, locked, show }

/// مين فينا؟: a question for everyone, a secret vote around the phone, then
/// the show: the votes are counted on a stage, and the result is on the front
/// page. Voting with the majority earns points.
class WhoRoundView extends ConsumerStatefulWidget {
  const WhoRoundView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<WhoRoundView> createState() => _WhoRoundViewState();
}

class _WhoRoundViewState extends ConsumerState<WhoRoundView> {
  late final List<WhoItem> _questions = ref.read(gameProvider.notifier).drawWho();
  late final List<Player> _voters = widget.game.turnOrder;

  int _q = 0;
  int _voter = 0;
  _Stage _stage = _Stage.question;
  final _votes = <int, int>{};
  VoteResult? _result;
  Timer? _lockTimer;
  late String _line = HostLines.pick(WhoLines.vote, widget.game.turnOrder.first.name);

  GameState get _game => ref.read(gameProvider)!;
  WhoItem get _question => _questions[_q];
  Player get _currentVoter => _voters[_voter];
  bool get _lastQuestion => _q == _questions.length - 1;

  void _go(_Stage s) => setState(() => _stage = s);

  void _startVoting() {
    _voter = 0;
    _votes.clear();
    _go(_Stage.handOff);
  }

  void _vote(Player target) {
    if (_stage != _Stage.vote) return;
    _votes[_currentVoter.id] = target.id;
    Sfx.instance
      ..play(Sound.pop)
      ..medium();
    _go(_Stage.locked);
    // The screen hides the vote by itself before the next hand-off.
    _lockTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      if (_voter < _voters.length - 1) {
        _voter++;
        _go(_Stage.handOff);
      } else {
        _line = HostLines.pick(WhoLines.allIn);
        _go(_Stage.show);
      }
    });
  }

  /// The votes count from now on, whatever the show does.
  void _open() => setState(() => _result = ref.read(gameProvider.notifier).recordWho(Map.of(_votes)));

  void _next() {
    if (_lastQuestion) {
      ref.read(gameProvider.notifier).finishRound();
      return;
    }
    setState(() {
      _q++;
      _result = null;
      _stage = _Stage.question;
      _line = HostLines.pick(WhoLines.vote, _voters.first.name);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // So that the curtain does not go up on an empty stage.
    NightBackground.prepare(context, GameScene.stage);
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = switch (_stage) {
      _Stage.handOff || _Stage.vote => _currentVoter.color,
      _ => null,
    };
    final show = _stage == _Stage.show;
    const side = 22.0;
    final bars = MediaQuery.paddingOf(context);
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: show ? GameScene.stage : const WhoRound().scene,
        veil: show ? SceneVeil.stage : SceneVeil.normal,
        glow: glow,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: side),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    RoundChip(widget.game.round, art: const WhoRound().art),
                    const Spacer(),
                    InfoChip(text: 'سؤال ${_q + 1} من ${_questions.length}'),
                  ],
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: c),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey('$_q-$_stage-$_voter'),
                      child: _body(bars + const EdgeInsets.symmetric(horizontal: side)),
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

  Widget _body(EdgeInsets inset) => switch (_stage) {
    _Stage.question => _QuestionStage(question: _question, game: _game, line: _line, onStart: _startVoting),
    _Stage.handOff => HandOffPanel(
      player: _currentVoter,
      team: _game.teamOf(_currentVoter),
      hint: 'صوّت ${_voter + 1} من ${_voters.length} • لا أحد يطل 👀',
      onReady: () => _go(_Stage.vote),
    ),
    _Stage.vote => _VoteStage(question: _question, voter: _currentVoter, players: _game.roster, onVote: _vote),
    _Stage.locked => const _LockedStage(),
    _Stage.show => WhoShow(
      question: _question.text,
      players: _game.roster,
      line: _line,
      inset: inset,
      quick: _q > 0,
      onOpen: _open,
      counts: _result?.counts,
      page: (_) => WhoFrontPage(
        question: _question.text,
        result: _result!,
        game: _game,
        nextLabel: _lastQuestion ? roundEndLabel(_game) : 'السؤال الجاي',
        lastStep: _lastQuestion,
        onNext: _next,
      ),
    ),
  };
}

class _QuestionStage extends StatelessWidget {
  const _QuestionStage({required this.question, required this.game, required this.line, required this.onStart});
  final String line;
  final WhoItem question;
  final GameState game;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 10),
        RoundProgress(current: game.roundIndex, total: game.roundCount),
        const SizedBox(height: 8),
        ScoreStrip(game: game),
        Expanded(
          child: Middle(
            children: [_QuestionCard(text: question.text).animate().scale(begin: const Offset(.7, .7), curve: Curves.elasticOut, duration: 900.ms)],
          ),
        ),
        HostRow(mood: HostMood.cheeky, line: line),
        const SizedBox(height: 12),
        BigButton(label: 'يلا نصوّت 🗳️', onPressed: onStart),
        const SizedBox(height: 18),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.text, this.small = false});
  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFC23A7A);
    if (small) {
      return ShowCard(
        color: color,
        fit: CardFit.hug,
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
        child: Text(text, style: AppText.question.copyWith(fontSize: 20, height: 1.35), textAlign: TextAlign.center),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          ShowCard(
            color: color,
            fit: CardFit.hug,
            high: 74,
            band: const Padding(
              padding: EdgeInsets.fromLTRB(16, 22, 16, 2),
              child: Center(child: ShowTitle('مين فينا', size: 40)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 26, 16, 26),
            child: Text(text, style: AppText.question.copyWith(fontSize: 30, height: 1.4), textAlign: TextAlign.center),
          ),
          // Laughing at all of them, from the edge of the card.
          Positioned(
            top: -46,
            child: const GameIcon(
              emoji: '🤭',
              asset: GameArt.who,
              size: 66,
            ).animate(onPlay: (c) => c.repeat(reverse: true)).rotate(begin: -.02, end: .02, duration: 700.ms, curve: Curves.easeInOut),
          ),
        ],
      ),
    );
  }
}

class _VoteStage extends StatelessWidget {
  const _VoteStage({required this.question, required this.voter, required this.players, required this.onVote});
  final WhoItem question;
  final Player voter;
  final List<Player> players;
  final ValueChanged<Player> onVote;

  @override
  Widget build(BuildContext context) {
    final others = players.where((p) => p != voter).toList();
    return Column(
      children: [
        const SizedBox(height: 14),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [PlayerChip(voter), const ShowTitle.cream('صوّت سرّاً', size: 26)]),
        ),
        const SizedBox(height: 8),
        _QuestionCard(text: question.text, small: true),
        const SizedBox(height: 14),
        Expanded(
          child: PlayerGrid(
            players: others,
            itemBuilder: (p, avatar) => PlayerPick(player: p, size: avatar, onTap: () => onVote(p)),
          ),
        ),
        const SizedBox(height: 8),
        Text('ما تقدر تصوّت لنفسك 😏', style: AppText.small.copyWith(color: AppColors.sand)),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// The vote drops into the box, and the lid falls shut behind it.
class _LockedStage extends StatefulWidget {
  const _LockedStage();

  @override
  State<_LockedStage> createState() => _LockedStageState();
}

class _LockedStageState extends State<_LockedStage> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  /// The vote is in at this point, and the lid is down at the next.
  static const _in = .44, _shut = .56;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value > 0 || _c.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      return;
    }
    Sfx.instance.play(Sound.paper);
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const width = 200.0;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 90),
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final fall = (_c.value / _in).clamp(0.0, 1.0), lid = Curves.easeIn.transform(((_c.value - _in) / (_shut - _in)).clamp(0.0, 1.0));
              final after = (_c.value - _shut) * 1000 / 1000, blow = after < 0 ? 0.0 : exp(-9 * after) * cos(28 * after);
              return VoteChest(
                width: width,
                open: .95 * (1 - lid),
                squash: .15 * blow,
                inside: CustomPaint(painter: _Falling(fall * fall)),
              );
            },
          ),
          const SizedBox(height: 14),
          const ShowTitle('صوتك انحفظ!', size: 46),
          const Text('عطه اللي بعدك', style: AppText.body),
        ],
      ),
    );
  }
}

/// A vote on its way down, from far above the box to deep inside.
class _Falling extends CustomPainter {
  const _Falling(this.way);
  final double way;

  @override
  void paint(Canvas canvas, Size size) {
    if (way >= 1) return;
    final to = VoteChest.mouth(size.width) + Offset(0, size.height * .4);
    paintBallot(canvas, to - Offset(0, (1 - way) * size.height * 1.9), size.width * .34, turn: .5 * (1 - way), flip: (1 - way) * 2.2, glow: .6);
  }

  @override
  bool shouldRepaint(_Falling old) => old.way != way;
}
