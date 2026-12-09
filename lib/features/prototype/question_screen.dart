import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/countdown_ring.dart';
import '../../widgets/flip_card.dart';
import '../../widgets/night_background.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import 'demo_data.dart';
import 'pass_phone_screen.dart';
import 'prototype_game.dart';
import 'winner_screen.dart';

enum _Phase { closed, answering, revealed }

/// One trivia turn: flip the card, beat the clock, pick an answer.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({super.key, required this.game});
  final PrototypeGame game;

  static const seconds = 15;

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  final _timer = CountdownController();
  late final Player _player = widget.game.currentPlayer;
  late final TriviaQuestion _q = widget.game.currentQuestion;
  late final List<String> _options = [_q.answer, ..._q.wrong]..shuffle();

  _Phase _phase = _Phase.closed;
  String? _picked;
  int _gained = 0;
  HostMood _mood = HostMood.normal;
  late String _line = HostLines.pick(HostLines.tapToFlip);

  void _onFlipped() {
    setState(() {
      _phase = _Phase.answering;
      _mood = HostMood.thinking;
      _line = 'يلا يا ${_player.name}… الساعة تمشي ⏳';
    });
    _timer.start();
  }

  void _answer(String option) {
    if (_phase != _Phase.answering) return;
    _timer.stop();
    final right = option == _q.answer;
    final left = _timer.secondsLeft;
    setState(() {
      _phase = _Phase.revealed;
      _picked = option;
      if (right) {
        _gained = PrototypeGame.pointsFor(left);
        _player.score += _gained;
        _mood = HostMood.happy;
        _line = HostLines.pick(HostLines.correct);
      } else {
        _mood = HostMood.shocked;
        _line = HostLines.pick(HostLines.wrong);
      }
    });
    if (right) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
    }
  }

  void _timeUp() {
    if (_phase != _Phase.answering) return;
    setState(() {
      _phase = _Phase.revealed;
      _mood = HostMood.sad;
      _line = HostLines.pick(HostLines.timeUp);
    });
  }

  void _next() {
    final g = widget.game;
    if (g.isLast) {
      goTo(context, WinnerScreen(game: g));
    } else {
      g.index++;
      goTo(context, PassPhoneScreen(game: g));
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    // Short screens (e.g. 800dp tall) get a smaller card and host.
    final compact = MediaQuery.sizeOf(context).height < 760;
    return Scaffold(
      body: NightBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    _Chip(text: '${_player.emoji} ${_player.name} • ${_player.score}', color: _player.color),
                    const Spacer(),
                    _Chip(text: 'سؤال ${g.index + 1} من ${g.questions.length}', color: Colors.white24),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('🧠 تحدي المعلومات', style: AppText.big),
                SizedBox(height: compact ? 8 : 24),
                // The card, with the timer sitting on its top edge.
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: FlipCard(
                        height: compact ? 205 : 250,
                        onFlipped: _onFlipped,
                        front: _CardFront(question: _q),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: _phase == _Phase.closed ? 0 : 1,
                      duration: const Duration(milliseconds: 250),
                      child: CountdownRing(controller: _timer, seconds: QuestionScreen.seconds, onTimeUp: _timeUp, size: 84),
                    ),
                    if (_phase == _Phase.revealed && _gained > 0)
                      Positioned(
                        top: 0,
                        left: 0,
                        child:
                            Text(
                                  '+$_gained',
                                  textDirection: TextDirection.ltr,
                                  style: AppText.logo.copyWith(fontSize: 54, color: AppColors.gold),
                                )
                                .animate()
                                .scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 700.ms)
                                .moveY(begin: 20, end: -24, duration: 900.ms, curve: Curves.easeOut),
                      ),
                    if (_phase == _Phase.revealed && _picked == null)
                      Positioned(
                        top: 150,
                        child: Transform.rotate(
                          angle: -.18,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.coral, width: 5),
                              borderRadius: BorderRadius.circular(14),
                              color: AppColors.cream.withValues(alpha: .9),
                            ),
                            child: Text('خلص الوقت!', style: AppText.logo.copyWith(fontSize: 46, color: AppColors.coral)),
                          ),
                        ).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 380.ms).fadeIn(),
                      ),
                  ],
                ),
                SizedBox(height: compact ? 14 : 22),
                Expanded(
                  child: _phase == _Phase.closed
                      ? const Center(
                          child: Text('👆 اكبس على الكرت', style: AppText.big),
                        ).animate(onPlay: (c) => c.repeat(reverse: true)).fadeIn().moveY(begin: 0, end: -8, duration: 700.ms)
                      : _OptionsGrid(
                          options: _options,
                          answer: _q.answer,
                          picked: _picked,
                          revealed: _phase == _Phase.revealed,
                          onPick: _answer,
                        ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Salloum(mood: _mood, size: compact ? 92 : 104),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.bottomStart,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, alignment: Alignment.bottomRight, child: c),
                          child: SpeechBubble(key: ValueKey(_line), text: _line, maxWidth: 400),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 66,
                  child: _phase == _Phase.revealed
                      ? BigButton(
                          label: g.isLast ? 'شوف الفايز 👑' : 'اللي بعده',
                          icon: g.isLast ? null : Icons.arrow_forward_rounded,
                          color: g.isLast ? AppColors.gold : AppColors.orange,
                          textColor: g.isLast ? AppColors.ink : Colors.white,
                          height: 60,
                          onPressed: _next,
                        ).animate().fadeIn(duration: 200.ms).slideY(begin: .6, curve: Curves.easeOutBack)
                      : null,
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(text, style: AppText.small.copyWith(color: AppColors.cream, fontSize: 16)),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({required this.question});
  final TriviaQuestion question;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 52, 22, 22),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: AppColors.turquoise.withValues(alpha: .18), borderRadius: BorderRadius.circular(12)),
            child: Text(question.category, style: AppText.small.copyWith(color: const Color(0xFF0E7C70))),
          ),
          const Spacer(),
          Text(question.text, style: AppText.question, textAlign: TextAlign.center),
          const Spacer(),
        ],
      ),
    );
  }
}

class _OptionsGrid extends StatelessWidget {
  const _OptionsGrid({required this.options, required this.answer, required this.picked, required this.revealed, required this.onPick});

  final List<String> options;
  final String answer;
  final String? picked;
  final bool revealed;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    Widget tile(int i) {
      final o = options[i];
      return Expanded(
        child: _OptionTile(
          text: o,
          state: !revealed
              ? _OptState.idle
              : o == answer
              ? _OptState.correct
              : o == picked
              ? _OptState.wrong
              : _OptState.dim,
          onTap: () => onPick(o),
        ).animate(delay: (80 * i).ms).fadeIn(duration: 200.ms).slideY(begin: .5, curve: Curves.easeOutBack),
      );
    }

    // Two rows that share whatever height the screen has left, so short
    // phones never clip the second row.
    return LayoutBuilder(
      builder: (context, c) {
        final rowH = ((c.maxHeight - 12) / 2).clamp(44.0, 72.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final r in [0, 2]) ...[
              if (r > 0) const SizedBox(height: 12),
              SizedBox(
                height: rowH,
                child: Row(children: [tile(r), const SizedBox(width: 12), tile(r + 1)]),
              ),
            ],
          ],
        );
      },
    );
  }
}

enum _OptState { idle, correct, wrong, dim }

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.text, required this.state, required this.onTap});
  final String text;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (state) {
      _OptState.idle => (AppColors.cream, AppColors.ink, null),
      _OptState.correct => (AppColors.turquoise, AppColors.ink, Icons.check_circle_rounded),
      _OptState.wrong => (AppColors.coral, Colors.white, Icons.cancel_rounded),
      _OptState.dim => (AppColors.cream.withValues(alpha: .25), AppColors.cream.withValues(alpha: .5), null),
    };
    Widget tile = GestureDetector(
      onTap: state == _OptState.idle ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Color.lerp(bg, Colors.black, .45)!, offset: const Offset(0, 5))],
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, color: fg, size: 24), const SizedBox(width: 6)],
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, style: AppText.button.copyWith(color: fg, fontSize: 24)),
              ),
            ),
          ],
        ),
      ),
    );
    if (state == _OptState.correct) {
      tile = tile.animate().scaleXY(begin: 1, end: 1.08, duration: 160.ms).then().scaleXY(begin: 1.08, end: 1, duration: 200.ms);
    } else if (state == _OptState.wrong) {
      tile = tile.animate().shake(hz: 6, offset: const Offset(8, 0), duration: 450.ms);
    }
    return tile;
  }
}
