import 'dart:async';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fade_edges.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/round_progress.dart';
import '../../game/pass_phone_view.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'who_lines.dart';
import 'who_round.dart';

enum _Stage { question, handOff, vote, locked, allIn, drumroll, reveal }

/// مين فينا؟: a question for everyone, a secret vote around the phone, then
/// a dramatic reveal. Voting with the majority earns points.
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
        _go(_Stage.allIn);
      }
    });
  }

  void _reveal() {
    _result = ref.read(gameProvider.notifier).recordWho(Map.of(_votes));
    Sfx.instance.play(Sound.drumroll);
    _go(_Stage.drumroll);
  }

  void _afterDrumroll() {
    Sfx.instance.stop(Sound.drumroll);
    final r = _result!;
    Sfx.instance
      ..play(r.chosen.isEmpty ? Sound.wrong : Sound.win)
      ..heavy();
    _go(_Stage.reveal);
  }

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
  void dispose() {
    _lockTimer?.cancel();
    Sfx.instance.stop(Sound.drumroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = switch (_stage) {
      _Stage.handOff || _Stage.vote => _currentVoter.color,
      _Stage.reveal when _result!.chosen.length == 1 => _game.playerById(_result!.chosen.first).color,
      _ => null,
    };
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: const WhoRound().scene,
        glow: glow,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    InfoChip(text: widget.game.round.title),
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
                    child: KeyedSubtree(key: ValueKey('$_q-$_stage-$_voter'), child: _body()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_stage) {
    _Stage.question => _QuestionStage(question: _question, game: _game, line: _line, onStart: _startVoting),
    _Stage.handOff => HandOffPanel(
      player: _currentVoter,
      team: _game.teamOf(_currentVoter),
      hint: 'صوّت ${_voter + 1} من ${_voters.length} • لا أحد يطل 👀',
      onReady: () => _go(_Stage.vote),
    ),
    _Stage.vote => _VoteStage(question: _question, voter: _currentVoter, players: _game.roster, onVote: _vote),
    _Stage.locked => const _LockedStage(),
    _Stage.allIn => _AllInStage(line: _line, onReveal: _reveal),
    _Stage.drumroll => CountdownSplash(caption: 'والفضيحة هي...', onDone: _afterDrumroll),
    _Stage.reveal => _RevealStage(
      question: _question,
      result: _result!,
      game: _game,
      nextLabel: _lastQuestion ? roundEndLabel(_game) : 'السؤال الجاي',
      lastStep: _lastQuestion,
      onNext: _next,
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
            children: [
              const Text('مين فينا', style: AppText.title).animate().fadeIn().slideY(begin: -.4),
              const SizedBox(height: 14),
              _QuestionCard(text: question.text).animate().scale(begin: const Offset(.7, .7), curve: Curves.elasticOut, duration: 900.ms),
            ],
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
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: small ? 14 : 34),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(small ? 20 : 28),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Column(
        children: [
          if (!small) const Text('🤭', style: TextStyle(fontSize: 46)),
          Text(text, style: small ? AppText.question.copyWith(fontSize: 20) : AppText.question.copyWith(fontSize: 28), textAlign: TextAlign.center),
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
        Text.rich(
          TextSpan(
            children: [
              faceIn(voter, size: 28),
              TextSpan(text: ' ${voter.name}، صوّت سرّاً:'),
            ],
          ),
          style: AppText.body.copyWith(color: voter.color, fontSize: 20),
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

class _LockedStage extends StatelessWidget {
  const _LockedStage();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '🔒',
            style: TextStyle(fontSize: 110),
          ).animate().scale(begin: const Offset(2, 2), curve: Curves.easeOutBack, duration: 380.ms).then().shake(hz: 4, rotation: .08, duration: 300.ms),
          const SizedBox(height: 10),
          Text('صوتك انحفظ!', style: AppText.logo.copyWith(fontSize: 48, color: AppColors.turquoise)),
          const Text('عطه اللي بعدك', style: AppText.body),
        ],
      ),
    );
  }
}

class _AllInStage extends StatelessWidget {
  const _AllInStage({required this.line, required this.onReveal});
  final String line;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        const Text(
          '🗳️',
          style: TextStyle(fontSize: 110),
        ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: 0, end: -12, duration: 700.ms, curve: Curves.easeInOut),
        const SizedBox(height: 8),
        Text('كل الأصوات وصلت!', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.gold)).animate().fadeIn().scale(),
        const Text('حطّوا الجوال بالنص… وخلونا نشوف', style: AppText.body),
        const Spacer(),
        HostRow(mood: HostMood.shocked, line: line),
        const SizedBox(height: 12),
        BigButton(label: 'اكشف الفضيحة 🥁', color: AppColors.coral, onPressed: onReveal),
        const SizedBox(height: 18),
      ],
    );
  }
}

class _RevealStage extends StatefulWidget {
  const _RevealStage({required this.question, required this.result, required this.game, required this.nextLabel, required this.lastStep, required this.onNext});

  final WhoItem question;
  final VoteResult result;
  final GameState game;
  final String nextLabel;
  final bool lastStep;
  final VoidCallback onNext;

  @override
  State<_RevealStage> createState() => _RevealStageState();
}

class _RevealStageState extends State<_RevealStage> {
  late final VoteResult r = widget.result;
  late final List<Player> chosen = [for (final id in r.chosen) widget.game.playerById(id)];
  late final (String, HostMood) _line = switch (chosen.length) {
    0 => (HostLines.pick(WhoLines.noOne), HostMood.facepalm),
    1 => (HostLines.pick(WhoLines.reveal, chosen.first.name), HostMood.laughing),
    _ => (HostLines.pick(WhoLines.tie), HostMood.shocked),
  };

  /// A burst of confetti over the chosen one when the result lands.
  final _burst = ConfettiController(duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (chosen.isNotEmpty) Future.delayed(const Duration(milliseconds: 350), () => mounted ? _burst.play() : null);
  }

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final rows = r.counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final winners = [for (final id in r.majorityVoters) g.playerById(id)];
    return Stack(
      children: [
        Column(
          children: [
            const SizedBox(height: 10),
            _QuestionCard(text: widget.question.text, small: true),
            SizedBox(height: fitted(context, 10, 18)),
            if (chosen.isEmpty)
              const Text('🤷', style: TextStyle(fontSize: 90)).animate().scale(curve: Curves.elasticOut, duration: 900.ms)
            else
              // However many share it, they take no more room than one does.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: fitted(context, 165, 185)),
                child: ShrinkToFit(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    children: [
                      for (final p in chosen)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PlayerAvatar(
                              emoji: p.emoji,
                              avatar: p.avatar,
                              color: p.color,
                              size: chosen.length > 1 ? 92 : fitted(context, 110, 130),
                              glow: true,
                              ring: AppColors.gold,
                            ),
                            FittedBox(
                              child: Text(
                                p.name,
                                style: AppText.logo.copyWith(fontSize: chosen.length > 1 ? 34 : 50, color: p.color),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1100.ms).then().shake(hz: 3, rotation: .05),
            if (chosen.isNotEmpty)
              Text(
                '${(100 * r.top / r.total).round()}٪ من الأصوات',
                style: AppText.big.copyWith(color: AppColors.gold, fontSize: 24),
              ).animate(delay: 500.ms).fadeIn(),
            SizedBox(height: fitted(context, 8, 14)),
            // Every name that got votes, with a bar.
            Expanded(
              child: FadeEdges(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    for (final (i, e) in rows.indexed) _VoteBar(player: g.playerById(e.key), votes: e.value, total: r.total, delay: 600 + 120 * i),
                    if (winners.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Text('🎯 فاهمين الجماعة', style: AppText.small.copyWith(color: AppColors.turquoise)),
                          Text(
                            '+${PartyNumbers.whoPoints * widget.game.multiplier}',
                            textDirection: TextDirection.ltr,
                            style: AppText.small.copyWith(color: AppColors.gold),
                          ),
                          for (final p in winners)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 24),
                                const SizedBox(width: 4),
                                Text(p.name, style: AppText.small.copyWith(color: AppColors.cream)),
                              ],
                            ),
                        ],
                      ).animate(delay: 1100.ms).fadeIn().slideY(begin: .4),
                    ],
                  ],
                ),
              ),
            ),
            HostRow(mood: _line.$2, line: _line.$1, size: fitted(context, 84, 100)),
            const SizedBox(height: 10),
            BigButton(
              label: widget.nextLabel,
              color: widget.lastStep ? AppColors.gold : AppColors.orange,
              textColor: widget.lastStep ? AppColors.ink : Colors.white,
              icon: widget.lastStep ? null : Icons.arrow_forward_rounded,
              height: 60,
              onPressed: widget.onNext,
            ).animate(delay: 900.ms).fadeIn().slideY(begin: .5),
            const SizedBox(height: 14),
          ],
        ),
        Positioned(
          top: fitted(context, 150, 190),
          left: 0,
          right: 0,
          child: Center(
            child: ConfettiWidget(
              confettiController: _burst,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 36,
              maxBlastForce: 40,
              minBlastForce: 12,
              gravity: .25,
              colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream],
            ),
          ),
        ),
      ],
    );
  }
}

class _VoteBar extends StatelessWidget {
  const _VoteBar({required this.player, required this.votes, required this.total, required this.delay});
  final Player player;
  final int votes;
  final int total;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: 30),
          const SizedBox(width: 6),
          SizedBox(
            width: 84,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(player.name, style: AppText.small),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 16,
                child: Stack(
                  children: [
                    Container(color: Colors.white12),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: votes / total),
                      duration: Duration(milliseconds: 700 + delay),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => FractionallySizedBox(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: v,
                        child: Container(color: player.color),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            child: Text(
              '$votes • ${(100 * votes / total).round()}٪',
              textAlign: TextAlign.end,
              style: AppText.small.copyWith(color: AppColors.cream),
            ),
          ),
        ],
      ),
    );
  }
}
