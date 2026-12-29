import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/theme.dart';
import '../../../game/models.dart';
import '../../../widgets/answer_slab.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/player_avatar.dart';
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
        _nameAndTime(p),
        const SizedBox(height: 8),
        Expanded(child: count == null ? _question(p) : _countdown(count!)),
      ],
    ),
  );

  Widget _nameAndTime(Player p) => Row(
    children: [
      PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 46, ring: winner == p ? AppColors.gold : null),
      const SizedBox(width: 6),
      Expanded(
        child: Align(alignment: AlignmentDirectional.centerStart, child: ShowTitle.cream(p.name, size: 28)),
      ),
      if (winner == p)
        const GameIcon(emoji: '👑', asset: GameArt.crown, size: 34).animate().scale(begin: const Offset(2.4, 2.4), curve: Curves.easeOutBack, duration: 300.ms),
      const SizedBox(width: 8),
      _Clock(left: left, stopped: over),
    ],
  );

  Widget _countdown(int n) => Center(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ShowTitle.cream('استعدّوا', size: 34),
          ShowTitle('$n', size: 150)
              .animate(key: ValueKey(n))
              .scale(begin: const Offset(2.2, 2.2), end: const Offset(1, 1), duration: 380.ms, curve: Curves.easeOutBack)
              .fadeIn(duration: 160.ms),
        ],
      ),
    ),
  );

  Widget _question(Player p) {
    final shut = locked.contains(p.id);
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF2A0F3A), width: 3),
              boxShadow: const [BoxShadow(color: Color(0x802A0F3A), offset: Offset(0, 5))],
            ),
            child: FitText(question.text, style: AppText.big.copyWith(fontSize: 27, height: 1.35, color: AppColors.ink)),
          ),
        ),
        const SizedBox(height: 13),
        Expanded(
          flex: 3,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                children: [
                  for (var r = 0; r < 2; r++) ...[
                    if (r > 0) const SizedBox(height: 12),
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < 2; c++) ...[if (c > 0) const SizedBox(width: 10), Expanded(child: _option(p, r * 2 + c, shut))],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              // Out of the way when the right answer lights up.
              if (shut) _Lock(gone: over),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(Player p, int i, bool shut) {
    if (i >= question.options.length) return const SizedBox.shrink();
    final right = over && i == question.answer, wrong = picked[p.id] == i && i != question.answer;
    return _Tile(
      text: question.options[i],
      look: right
          ? _Look.right
          : wrong
          ? _Look.wrong
          : _Look.plain,
      dim: !right && !wrong && (shut || over),
      cheer: right && winner == p,
      onTap: () => onAnswer(p, i),
    );
  }
}

enum _Look { plain, right, wrong }

/// An answer to press.
class _Tile extends StatefulWidget {
  const _Tile({required this.text, required this.look, required this.dim, required this.cheer, required this.onTap});
  final String text;
  final _Look look;
  final bool dim, cheer;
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
  Widget build(BuildContext context) {
    final (light, face, side) = switch (widget.look) {
      _Look.plain => (const Color(0xFF52309A), const Color(0xFF351A6B), const Color(0xFF1A0936)),
      _Look.right => (const Color(0xFF43EBC0), const Color(0xFF14B892), const Color(0xFF065E4C)),
      _Look.wrong => (const Color(0xFFFF8A90), const Color(0xFFEB4154), const Color(0xFF8A1228)),
    };
    final sign = switch (widget.look) {
      _Look.plain => null,
      _Look.right => Icons.check_rounded,
      _Look.wrong => Icons.close_rounded,
    };
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedOpacity(
        opacity: widget.dim ? .42 : 1,
        duration: const Duration(milliseconds: 200),
        child: Stack(
          key: _here,
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, face]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: widget.look == _Look.plain ? const Color(0x66FFFFFF) : Colors.white, width: 2),
                boxShadow: [BoxShadow(color: side, offset: const Offset(0, 5))],
              ),
              child: AnswerText(widget.text, style: AppText.button.copyWith(fontSize: 23, color: Colors.white)),
            ),
            if (sign != null)
              PositionedDirectional(
                top: -9,
                start: -5,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: side, width: 2.5),
                  ),
                  child: Icon(sign, size: 21, color: side),
                ).animate().scale(begin: const Offset(0, 0), curve: Curves.easeOutBack, duration: 220.ms),
              ),
          ],
        ),
      ),
    );
  }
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

/// What is left of the time: a ring that runs out, with the seconds in it.
class _Clock extends StatelessWidget {
  const _Clock({required this.left, required this.stopped});
  final int left;
  final bool stopped;

  static const size = 54.0;

  @override
  Widget build(BuildContext context) {
    final hurry = left <= 5 && !stopped;
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: left / PartyNumbers.duelSeconds),
        duration: const Duration(seconds: 1),
        builder: (_, part, child) => CustomPaint(painter: _ClockPainter(part, hurry ? AppColors.coral : AppColors.turquoise), child: child),
        child: Center(
          child: Text(
            '$left',
            key: const ValueKey('duel seconds'),
            style: AppText.logo.copyWith(fontSize: 26, height: 1.25, color: hurry ? AppColors.coral : AppColors.cream),
          ).animate(key: ValueKey(hurry ? left : -1)).scaleXY(begin: hurry ? 1.45 : 1, end: 1, duration: 300.ms),
        ),
      ),
    );
  }
}

class _ClockPainter extends CustomPainter {
  const _ClockPainter(this.part, this.color);
  final double part;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas
      ..drawCircle(c, r, Paint()..color = const Color(0xFF2A0F3A))
      ..drawCircle(c, r - 2, Paint()..color = AppColors.gold)
      ..drawCircle(c, r - 4.5, Paint()..color = const Color(0xFF1C0B38))
      ..drawArc(
        Rect.fromCircle(center: c, radius: r - 8),
        -1.5708,
        -6.2832 * part,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.part != part || old.color != color;
}
