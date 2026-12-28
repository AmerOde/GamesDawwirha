import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/models.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/falling_crown.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/lit_picture.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/player_bust.dart';
import '../../../widgets/show_time.dart';
import '../../../widgets/show_title.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';

/// How the duel ended. The color of the winner has just taken the screen: now
/// they come up in the middle of it, and the crown falls on their head.
class DuelResult extends StatefulWidget {
  const DuelResult({
    super.key,
    required this.pair,
    this.winner,
    required this.won,
    required this.lost,
    required this.answer,
    required this.line,
    required this.onNext,
  });

  final (Player, Player) pair;

  /// Null when nobody knew the answer.
  final Player? winner;

  /// What the winner got, and what the other really had to give.
  final int won, lost;
  final String answer, line;
  final VoidCallback onNext;

  /// When whoever is shown is up, when the crown is on, when the name is
  /// hammered on, and when all is there.
  static const up = 540, crowned = 1060, named = 1420, all = 2500;

  @override
  State<DuelResult> createState() => _DuelResultState();
}

class _DuelResultState extends State<DuelResult> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    upperBound: DuelResult.all.toDouble(),
    duration: const Duration(milliseconds: DuelResult.all),
  )..addListener(() => _cues.at(_t));

  late final _cues = Cues([
    (0, () => Sfx.instance.play(Sound.whoosh)),
    if (widget.winner == null)
      (
        DuelResult.up,
        () => Sfx.instance
          ..play(Sound.stamp)
          ..medium(),
      )
    else ...[
      (
        DuelResult.up,
        () => Sfx.instance
          ..play(Sound.slam)
          ..heavy(),
      ),
      (
        DuelResult.crowned,
        () => Sfx.instance
          ..play(Sound.win)
          ..medium(),
      ),
      (DuelResult.named, () => Sfx.instance.medium()),
    ],
  ]);

  double get _t => _c.value;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      _c.value = _c.upperBound;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _hits(num at, Widget child, {double from = 2.2}) => Hammered(clock: _c, at: at, from: from, child: child);

  @override
  Widget build(BuildContext context) {
    final winner = widget.winner;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Column(
          children: [
            const SizedBox(height: 4),
            Expanded(
              child: Middle(
                children: [
                  if (winner == null) _nobody() else ..._won(winner),
                  const SizedBox(height: 12),
                  _hits(winner == null ? 1100 : 2060, _Answer(widget.answer), from: .5),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            HostRow(mood: winner == null ? HostMood.sad : HostMood.celebrating, line: widget.line),
            const SizedBox(height: 12),
            BigButton(label: 'الجولة الجاية', icon: Icons.arrow_forward_rounded, onPressed: widget.onNext),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  List<Widget> _won(Player winner) {
    final loser = winner == widget.pair.$1 ? widget.pair.$2 : widget.pair.$1;
    final size = MediaQuery.sizeOf(context), high = min(size.width * .72, size.height * .31), crown = high * .45;
    return [
      _onLedge(
        wide: high * 1.14,
        // The crown goes down on the head, not on the hair.
        high: high + crown * .52,
        title: ShowTitle(winner.name, size: 60),
        at: DuelResult.named,
        children: [
          Positioned(
            bottom: high * -.62,
            child: _hits(DuelResult.up + 120, SunRays(size: high * 2.3, color: Colors.white, rays: 16), from: .4),
          ),
          AnimatedBuilder(
            animation: _c,
            child: PlayerBust(emoji: winner.emoji, avatar: winner.avatar, high: high),
            builder: (_, child) {
              final come = span(_t, 200, DuelResult.up, Curves.easeInCubic);
              final blow = swing(_t, DuelResult.up, fast: 26, calm: 7), hit = swing(_t, DuelResult.crowned, fast: 30, calm: 9);
              return Opacity(
                opacity: span(_t, 200, 260),
                child: Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scaleX: (.15 + .85 * come) * (1 + .08 * blow + .04 * hit),
                  scaleY: (.15 + .85 * come) * (1 - .08 * blow - .05 * hit),
                  child: child,
                ),
              );
            },
          ),
          Positioned(
            top: 0,
            child: FallingCrown(clock: _c, lands: DuelResult.crowned, wide: crown),
          ),
          Positioned.fill(child: CustomPaint(painter: _GlitterPainter(_c))),
        ],
      ),
      _hits(
        1660,
        Directionality(
          textDirection: TextDirection.ltr,
          child: ShowTitle('+${widget.won}', size: 48, color: Colors.white, edge: const Color(0xFFB9A7D8)),
        ),
      ),
      const SizedBox(height: 4),
      _hits(1860, _Loser(loser, lost: widget.lost), from: .5),
    ];
  }

  /// Someone on the golden edge, and what is hammered on it.
  Widget _onLedge({required double wide, required double high, required Widget title, required int at, required List<Widget> children}) => SizedBox(
    width: wide,
    height: high + GoldLedge.thick / 2 + 34,
    child: Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 34 + GoldLedge.thick / 2,
          height: high,
          child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: children),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 34,
          child: AnimatedBuilder(
            animation: _c,
            child: const GoldLedge(),
            builder: (_, child) => Transform.scale(scaleX: span(_t, 220, 420, Curves.easeOut), child: child),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 68 + GoldLedge.thick,
          child: Center(child: _hits(at, title)),
        ),
      ],
    ),
  );

  Widget _nobody() {
    final size = MediaQuery.sizeOf(context), high = min(size.width * .42, size.height * .2);
    Widget one(Player p, {required bool first}) => Expanded(
      child: AnimatedBuilder(
        animation: _c,
        // Nobody shines.
        child: ColorFiltered(
          colorFilter: LitPicture.filter(.15, .86),
          child: PlayerBust(emoji: p.emoji, avatar: p.avatar, high: high, flip: first),
        ),
        builder: (_, child) => Opacity(
          opacity: span(_t, 200, 340),
          child: Transform.translate(offset: Offset((first ? 1 : -1) * 170 * (1 - span(_t, 200, 460, Curves.easeOutCubic)), 0), child: child),
        ),
      ),
    );
    return _onLedge(
      wide: high * 2.2,
      high: high,
      title: const ShowTitle('تعادل!', size: 62),
      at: DuelResult.up,
      children: [
        Row(children: [one(widget.pair.$1, first: true), one(widget.pair.$2, first: false)]),
      ],
    );
  }
}

/// Who had to give, and how much.
class _Loser extends StatelessWidget {
  const _Loser(this.player, {required this.lost});
  final Player player;
  final int lost;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(5, 4, 16, 4),
    decoration: BoxDecoration(
      color: const Color(0xE62A0F3A),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: const Color(0x66FFFFFF), width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.color, size: 40),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(player.name, style: AppText.big.copyWith(fontSize: 23, color: AppColors.cream)),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          // Nobody goes below zero.
          lost == 0 ? 'صفر أصلاً' : '-$lost',
          textDirection: lost == 0 ? null : TextDirection.ltr,
          style: AppText.logo.copyWith(fontSize: 27, height: 1.2, color: const Color(0xFFFF8A90)),
        ),
      ],
    ),
  );
}

class _Answer extends StatelessWidget {
  const _Answer(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF2A0F3A), width: 3),
      boxShadow: const [BoxShadow(color: Color(0x802A0F3A), offset: Offset(0, 4))],
    ),
    child: Text(
      'الجواب: $text',
      textAlign: TextAlign.center,
      style: AppText.button.copyWith(fontSize: 20, height: 1.35, color: AppColors.ink),
    ),
  );
}

/// The stars that fly off the head when the crown lands on it.
class _GlitterPainter extends CustomPainter {
  _GlitterPainter(this.time) : super(repaint: time);
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = span(time.value, DuelResult.crowned, DuelResult.crowned + 760);
    if (t <= 0 || t >= 1) return;
    final r = Random(4), from = Offset(size.width / 2, size.height * .17), go = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 26; i++) {
      final way = Offset.fromDirection((i + r.nextDouble()) / 26 * 2 * pi), far = size.width * (.3 + .42 * r.nextDouble()) * go;
      final at = from + way * far + Offset(0, 60 * t * t), big = (4 + 6 * r.nextDouble()) * (1 - t * .6);
      final star = Path();
      for (var k = 0; k < 8; k++) {
        final p = at + Offset.fromDirection(k * pi / 4 + t * 3 + i, k.isEven ? big : big * .36);
        k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(star..close(), Paint()..color = (i.isEven ? const Color(0xFFFFE27A) : Colors.white).withValues(alpha: 1 - t * t));
    }
  }

  @override
  bool shouldRepaint(_GlitterPainter old) => old.time != time;
}
