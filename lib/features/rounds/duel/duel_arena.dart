import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/theme.dart';
import '../../../game/models.dart';
import '../../../widgets/answer_slab.dart';
import '../../../widgets/countdown_ring.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/show_card.dart';
import '../../../widgets/show_title.dart';
import 'duel_intro.dart';

/// A trivia item with its options shuffled once, so both duel halves show
/// the same order.
class TriviaQuestion {
  TriviaQuestion._(this.text, this.options, this.answer);

  factory TriviaQuestion.of(TriviaItem t) {
    final options = [t.answer, ...t.wrong.take(3)]..shuffle();
    return TriviaQuestion._(t.text, options, options.indexOf(t.answer));
  }

  final String text;
  final List<String> options;
  final int answer;
}

/// The phone lies between the two: each has the same question on their own
/// half, and the upper one is upside down for the player who sits across.
class DuelArena extends StatelessWidget {
  const DuelArena({
    super.key,
    required this.pair,
    required this.question,
    required this.left,
    required this.onAnswer,
    this.count,
    this.picked = const {},
    this.locked = const {},
    this.over = false,
    this.winner,
  });

  final (Player, Player) pair;
  final TriviaQuestion question;

  /// What is left of the time, in seconds.
  final int left;
  final void Function(Player, int option) onAnswer;

  /// 3, 2, 1 before the question comes. Null once it is there.
  final int? count;

  /// Per player id: what they answered, and whether that was wrong.
  final Map<int, int> picked;
  final Set<int> locked;
  final bool over;
  final Player? winner;

  /// What the lightning has for itself between the halves.
  static const _seam = 40.0;

  /// How big the portrait and the clock are, how far they lean out over the
  /// card, and how high the band is that they are on.
  static const _face = 58.0, _clock = 64.0, _out = 12.0, _band = 44.0;

  /// The color of [p]'s half. It goes [out] when they are locked, and in the
  /// end when nobody has won.
  static Color colorOf(Player p, {required bool out}) => out ? Color.lerp(p.color, const Color(0xFF5B5470), .86)! : p.color;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Stack(
      alignment: Alignment.center,
      children: [
        Column(
          children: [
            Expanded(child: RotatedBox(quarterTurns: 2, child: _half(pair.$1))),
            const SizedBox(height: _seam),
            Expanded(child: _half(pair.$2)),
          ],
        ),
        const IgnorePointer(child: VersusBadge(size: 66)),
      ],
    ),
  );

  Widget _half(Player p) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
    child: Column(
      children: [
        Expanded(flex: 6, child: _card(p)),
        const SizedBox(height: 19),
        Expanded(flex: 5, child: _answers(p)),
      ],
    ),
  );

  /// Whose half it is, what is left of the time, and the question.
  Widget _card(Player p) {
    final hurry = left <= 5 && !over;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          top: _out,
          child: ShowCard(
            color: colorOf(p, out: locked.contains(p.id) || (over && winner == null)),
            high: _band,
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 3),
            band: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(_face + 7, 0, _clock + 7, 0),
              child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle.cream(p.name, size: 28)),
            ),
            child: count != null
                ? Center(
                    child: Text('استعدّوا', style: AppText.big.copyWith(fontSize: 34, color: AppColors.ink)),
                  )
                : Center(
                    child: FitText(question.text, style: AppText.big.copyWith(fontSize: 27, height: 1.35, color: AppColors.ink)),
                  ).animate().fadeIn(duration: 120.ms).scaleXY(begin: .8, end: 1, duration: 260.ms, curve: Curves.easeOutBack),
          ),
        ),
        PositionedDirectional(
          top: 0,
          start: 9,
          child: PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: _face, ring: winner == p ? AppColors.gold : null),
        ),
        if (winner == p)
          PositionedDirectional(
            top: -20,
            start: 9 + (_face - 38) / 2,
            child: const GameIcon(
              emoji: '👑',
              asset: GameArt.crown,
              size: 38,
            ).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 300.ms),
          ),
        PositionedDirectional(
          top: 0,
          end: 9,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: left / PartyNumbers.duelSeconds),
            duration: const Duration(seconds: 1),
            builder: (_, part, _) => ClockFace(left: part, seconds: left, size: _clock, urgent: hurry),
          ).animate(key: ValueKey(hurry ? left : -1)).scaleXY(begin: hurry ? 1.2 : 1, end: 1, duration: 300.ms),
        ),
      ],
    );
  }

  Widget _answers(Player p) {
    if (count case final n?) {
      return Center(
        child: ShowTitle('$n', size: 160)
            .animate(key: ValueKey(n))
            .scale(begin: const Offset(2.2, 2.2), end: const Offset(1, 1), duration: 380.ms, curve: Curves.easeOutBack)
            .fadeIn(duration: 160.ms),
      );
    }
    final shut = locked.contains(p.id);
    return Stack(
      alignment: Alignment.center,
      children: [
        AnswerGrid(count: question.options.length, high: 88, gap: 14, slab: (i) => _option(p, i, shut)),
        // Out of the way when the right answer lights up.
        if (shut) _Lock(gone: over),
      ],
    );
  }

  Widget _option(Player p, int i, bool shut) {
    final right = over && i == question.answer;
    return _Tile(
          text: question.options[i],
          place: i,
          state: right
              ? AnswerState.right
              : picked[p.id] == i
              ? AnswerState.wrong
              : shut || over
              ? AnswerState.passed
              : AnswerState.open,
          cheer: right && winner == p,
          onTap: () => onAnswer(p, i),
        )
        // One after the other, once the question is there.
        .animate(delay: (50 * i).ms)
        .fadeIn(duration: 120.ms)
        .scaleXY(begin: .7, end: 1, duration: 260.ms, curve: Curves.easeOutBack);
  }
}

/// An answer to press. Sparks fly out of the one that wins.
class _Tile extends StatefulWidget {
  const _Tile({required this.text, required this.place, required this.state, required this.cheer, required this.onTap});
  final String text;
  final int place;
  final AnswerState state;
  final bool cheer;
  final VoidCallback onTap;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  final _here = GlobalKey();

  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    if (widget.cheer && !old.cheer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = mounted ? Juice.centerOf(_here) : null;
        if (at != null) Juice.burst(context, at, count: 30, spread: 170);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AnswerSlab(key: _here, text: widget.text, place: widget.place, state: widget.state, size: 23, onTap: widget.onTap);
}

/// The wrong answer has locked this half.
class _Lock extends StatelessWidget {
  const _Lock({required this.gone});
  final bool gone;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedOpacity(
      opacity: gone ? 0 : 1,
      duration: const Duration(milliseconds: 200),
      child:
          Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFFFF7D84), Color(0xFFD42F45)]),
                  border: Border.all(color: AppColors.gold, width: 5),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFF2A0F3A), spreadRadius: 3),
                    BoxShadow(color: Color(0x80000000), blurRadius: 14, offset: Offset(0, 6)),
                  ],
                ),
                child: const Icon(Icons.lock_rounded, size: 40, color: Colors.white),
              )
              .animate()
              .scale(begin: const Offset(3, 3), end: const Offset(1, 1), curve: Curves.easeIn, duration: 200.ms)
              .fadeIn(duration: 90.ms)
              .then()
              .shake(hz: 7, rotation: .12, duration: 380.ms),
    ),
  );
}
