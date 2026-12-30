import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/numbers.dart';
import '../../../core/theme.dart';
import '../../../game/models.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/player_bust.dart';
import '../../../widgets/show_time.dart';
import '../../../widgets/show_title.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'split_field.dart';

/// What a fight between two is called, how it goes, and what starts it.
typedef FightCard = ({String title, List<(IconData, Color, String)> rules, IconData counts, String button, String sign, Color color, HostMood mood});

/// Who is against whom: their names on the edge of the board that they stand
/// on, see [DuelFighters], and under it what happens now.
class DuelIntro extends StatelessWidget {
  const DuelIntro({
    super.key,
    required this.pair,
    required this.scores,
    required this.pose,
    required this.clock,
    required this.line,
    required this.onReady,
    this.card = revenge,
  });

  final (Player, Player) pair;

  /// What each of them has: points, or whatever else the [card] counts.
  final (int, int) scores;
  final FightCard card;

  /// The halves of the [board].
  final SplitPose pose;

  /// In milliseconds, from the beginning on: the one that opens the halves.
  final Animation<double> clock;
  final String line;
  final VoidCallback onReady;

  /// When the «VS» is hammered on, and when all of it is there.
  static const stamped = 960, all = 2100;

  /// How big a player is on the board of a screen of [size].
  static double _high(Size size) => min(size.width * .6, size.height * .285);

  /// Where the board ends: under the title and the two of them.
  static SplitPose board(Size size, EdgeInsets edges, {required Color first, required Color second}) {
    final floor = edges.top + 58 + _high(size);
    return SplitPose(middle: Offset(size.width / 2, floor * .56), angle: pi / 2 + .16, floor: floor, slant: 10, first: first, second: second);
  }

  double get _t => clock.value;

  /// There from [at] on: it pops up.
  Widget _pop(num at, Widget child, {double from = .3}) => AnimatedBuilder(
    animation: clock,
    child: child,
    builder: (_, child) {
      final t = span(_t, at, at + 420);
      return Opacity(
        opacity: span(t, 0, .25),
        child: Transform.scale(scale: from + (1 - from) * Curves.easeOutBack.transform(t), child: child),
      );
    },
  );

  Widget _comes(num at, Widget child) => AnimatedBuilder(
    animation: clock,
    child: child,
    builder: (_, child) {
      final t = span(_t, at, at + 320, Curves.easeOutCubic);
      return Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(34 * (1 - t), 0), child: child),
      );
    },
  );

  /// ⚔️ الثأر
  static const FightCard revenge = (
    title: 'الثأر!',
    rules: [
      (Icons.stay_primary_portrait_rounded, AppColors.turquoise, 'حطّوا الجوال بينكم، كل واحد من جهته'),
      (Icons.bolt_rounded, AppColors.gold, 'سؤال واحد، وأول جواب صح ياخذ ${PartyNumbers.duelPoints} من الثاني'),
      (Icons.lock_rounded, AppColors.coral, 'جواب غلط؟ تنقفل جهتك'),
    ],
    counts: Icons.star_rounded,
    button: 'جاهزين',
    sign: GameArt.duel,
    color: AppColors.coral,
    mood: HostMood.angry,
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), edges = MediaQuery.viewPaddingOf(context);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: edges.top + 2,
          child: Center(child: _pop(1180, ShowTitle(card.title, size: 64))),
        ),
        _versus(size),
        _name(size, pair.$1, scores.$1, first: true),
        _name(size, pair.$2, scores.$2, first: false),
        Positioned(
          left: 20 + edges.left,
          right: 20 + edges.right,
          top: pose.floor + 66,
          bottom: edges.bottom,
          child: Column(
            children: [
              Expanded(child: Middle(children: [for (final (i, rule) in card.rules.indexed) _comes(1350 + 120 * i, _rule(rule))])),
              _comes(1500, HostRow(mood: card.mood, line: line, delay: const Duration(milliseconds: 1550))),
              const SizedBox(height: 12),
              BigButton(
                label: card.button,
                sign: card.sign,
                color: card.color,
                textColor: card.color == AppColors.gold ? AppColors.ink : Colors.white,
                onPressed: onReady,
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rule((IconData, Color, String) rule) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: rule.$2,
            border: Border.all(color: const Color(0xFF2A0F3A), width: 2.5),
          ),
          child: Icon(rule.$1, size: 19, color: AppColors.ink),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(rule.$3, style: AppText.body.copyWith(fontSize: 17.5, height: 1.3))),
      ],
    ),
  );

  /// Hammered on the edge of the board, with the points under it.
  Widget _name(Size size, Player p, int score, {required bool first}) => Positioned(
    left: size.width * (first ? .5 : 0) + 8,
    width: size.width / 2 - 16,
    top: pose.floor + (first ? -pose.slant : pose.slant) / 4 - 30,
    child: _pop(
      720,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 58, child: Center(child: ShowTitle.cream(p.name, size: 40))),
          _Points(score, card.counts),
        ],
      ),
      from: 1.8,
    ),
  );

  Widget _versus(Size size) {
    final high = _high(size), y = pose.floor - high * .3;
    final x = pose.middle.dx + (y - pose.middle.dy) * cos(pose.angle) / sin(pose.angle), wide = high * .5;
    return Positioned(
      left: x - wide / 2,
      top: y - wide / 2,
      width: wide,
      height: wide,
      child: AnimatedBuilder(
        animation: clock,
        child: VersusBadge(size: wide),
        builder: (_, child) {
          final down = span(_t, stamped - 200, stamped), hit = swing(_t, stamped, fast: 34, calm: 9);
          return Opacity(
            opacity: span(down, 0, .4),
            child: Transform.rotate(
              angle: -.7 * (1 - down) + .12 * hit,
              child: Transform.scale(scale: 1 + 2.4 * (1 - Curves.easeIn.transform(down)) - .1 * hit, child: child),
            ),
          );
        },
      ),
    );
  }
}

/// The two of them, big, each in their half of [DuelIntro.board]. They come in
/// with it, and can't stand still.
class DuelFighters extends StatefulWidget {
  const DuelFighters({super.key, required this.pair, required this.pose, required this.clock});
  final (Player, Player) pair;
  final SplitPose pose;

  /// The one of [DuelIntro].
  final Animation<double> clock;

  @override
  State<DuelFighters> createState() => _DuelFightersState();
}

class _DuelFightersState extends State<DuelFighters> with SingleTickerProviderStateMixin {
  late final _lean = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _lean.stop() : _lean.repeat(reverse: true);
  }

  @override
  void dispose() {
    _lean.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [_one(widget.pair.$1, first: true), _one(widget.pair.$2, first: false)]);

  Widget _one(Player p, {required bool first}) {
    final size = MediaQuery.sizeOf(context), pose = widget.pose, high = DuelIntro._high(size), side = first ? 1.0 : -1.0;
    return AnimatedBuilder(
      animation: Listenable.merge([widget.clock, _lean]),
      child: PlayerBust(emoji: p.emoji, avatar: p.avatar, high: high, flip: first),
      builder: (_, child) {
        // Each leans towards the other in turn.
        final t = widget.clock.value, lean = Curves.easeInOut.transform(first ? _lean.value : 1 - _lean.value);
        return Transform.translate(
          offset: pose.across * side * (SplitField.opened(pose, t).apart + 9 * swing(t, SplitField.meets, fast: 30, calm: 9).abs()),
          child: ClipPath(
            clipper: HalfClipper(pose, first: first),
            child: Stack(
              children: [
                Positioned(
                  left: size.width * (first ? .5 : 0),
                  width: size.width / 2,
                  top: pose.floor - high,
                  height: high,
                  child: Transform.translate(
                    offset: Offset(side * 5 * (1 - lean), 0),
                    child: Transform.scale(alignment: Alignment.bottomCenter, scale: 1 + .018 * lean, child: child),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// «VS» on a burst out of a comic book.
class VersusBadge extends StatelessWidget {
  const VersusBadge({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: const _BurstPainter(),
      child: Center(
        child: Transform.rotate(angle: -.12, child: ShowTitle('VS', size: size * .46)),
      ),
    ),
  );
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    Path star(double far) {
      const spikes = 13;
      final out = Random(11);
      return Path()..addPolygon([
        for (var i = 0; i < spikes * 2; i++) c + Offset.fromDirection(i * pi / spikes - pi / 2, r * far * (i.isEven ? .9 + .1 * out.nextDouble() : .7)),
      ], true);
    }

    canvas
      ..drawPath(star(1).shift(Offset(0, r * .07)), Paint()..color = const Color(0x66000000))
      ..drawPath(star(1), Paint()..color = const Color(0xFF2A0F3A))
      ..drawPath(star(.88), Paint()..color = AppColors.gold)
      ..drawPath(
        star(.78),
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFFFF9A6B), AppColors.coral, Color(0xFFD3283F)], stops: [0, .55, 1]).createShader(Offset.zero & size),
      );
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

/// What someone has, before it is fought over.
class _Points extends StatelessWidget {
  const _Points(this.score, this.icon);
  final int score;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
    decoration: BoxDecoration(
      color: const Color(0xE62A0F3A),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.gold, width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.gold, size: 20),
        const SizedBox(width: 4),
        Text('$score', style: AppText.big.copyWith(fontSize: 21, height: 1.25, color: AppColors.cream)),
      ],
    ),
  );
}
