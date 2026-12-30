import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_time.dart';
import '../../widgets/show_title.dart';
import 'winner_stage.dart';

/// For a screen with the last show on it: the podium fills up from the third
/// place on, the drum rolls, and the winner comes up in the flash of all the
/// lights.
mixin WinnerShow<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  /// The whole table, the best first.
  List<Standing> get ranking;

  /// The winner is there.
  void onReveal() {}

  late final List<Standing> winners = ranking.where((p) => p.score == ranking.first.score).toList();
  late final String winnerName = winners.map((p) => p.label).join(' و');

  /// Everyone on zero: nobody gets the crown.
  late final bool nobody = ranking.first.score == 0;
  bool get tie => winners.length > 1;

  /// Three or more on the board and someone scored: show the podium.
  late final bool podium = ranking.length >= 3 && !nobody;

  /// Equal scores share a rank.
  int rankOf(Standing s) => 1 + ranking.where((o) => o.score > s.score).length;
  late final List<int> _ranks = podium ? [for (final s in ranking.take(3)) rankOf(s)] : const [];
  late final WinnerPlan plan = WinnerPlan(_ranks);

  /// The show, in milliseconds.
  late final AnimationController clock = AnimationController(
    vsync: this,
    upperBound: plan.all.toDouble(),
    duration: Duration(milliseconds: plan.all),
  )..addListener(_tick);

  late final _cues = Cues([
    (150, () => Sfx.instance.play(Sound.spot)),
    for (final rank in plan.lower)
      (
        plan.up(rank),
        () => Sfx.instance
          ..play(Sound.slam)
          ..medium(),
      ),
    (plan.roll, () => Sfx.instance.play(Sound.drumroll)),
    (plan.reveal, _reveal),
    if (!nobody)
      (
        plan.crowned,
        () => Sfx.instance
          ..play(Sound.star3)
          ..medium(),
      ),
  ]);

  final _confettiL = ConfettiController(duration: const Duration(seconds: 3));
  final _confettiR = ConfettiController(duration: const Duration(seconds: 3));
  final _confettiC = ConfettiController(duration: const Duration(milliseconds: 600));

  bool _begun = false, revealed = false;
  late String _title = _titleAt(0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    NightBackground.prepare(context, GameScene.stage);
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      clock.value = clock.upperBound;
      _reveal();
    } else {
      clock.forward();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    Sfx.instance.stop(Sound.drumroll);
    _confettiL.dispose();
    _confettiR.dispose();
    _confettiC.dispose();
    super.dispose();
  }

  void _tick() {
    _cues.at(clock.value);
    final title = _titleAt(clock.value);
    if (title != _title) setState(() => _title = title);
  }

  /// What the show has come to.
  String _titleAt(double t) {
    if (t >= plan.reveal) {
      return nobody
          ? 'ما أحد فاز!'
          : tie
          ? 'تعادل!'
          : 'فايز السهرة';
    }
    if (t < plan.roll - 150) {
      for (final rank in plan.lower) {
        if (t < plan.up(rank) + 550) return rank == 3 ? 'المركز الثالث' : 'المركز الثاني';
      }
    }
    return 'والفايز هو...';
  }

  void _reveal() {
    if (!mounted) return;
    setState(() {
      revealed = true;
      onReveal();
    });
    if (nobody) {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
      return;
    }
    Sfx.instance
      ..play(Sound.win)
      ..heavy();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _confettiC.play();
    _confettiL.play();
    _confettiR.play();
  }

  /// What the show has come to, with party poppers when somebody has won.
  Widget get showTitle => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (revealed && !nobody) _popper(flip: true),
        ShowTitle(
          _title,
          size: 42,
        ).animate(key: ValueKey(_title)).fadeIn(duration: 160.ms).scale(begin: const Offset(1.5, 1.5), curve: Curves.easeOutBack, duration: 320.ms),
        if (revealed && !nobody) _popper(),
      ],
    ),
  );

  /// A party popper beside the title; [flip] mirrors it for the other side.
  Widget _popper({bool flip = false}) => Transform.flip(
    flipX: flip,
    child: const ArtImage(GameArt.confettiBurst, width: 40, height: 40),
  ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack);

  /// The podium or the winner, and when the winner is known what is [under]
  /// it: the rest of the table. The stage begins [side] from the edges. Where
  /// there is no room to see [keep] of that at once, a winner who has the stage
  /// alone gets smaller.
  Widget stage({double side = 16, double keep = 0, required List<Widget> under}) => LayoutBuilder(
    builder: (context, room) {
      final phone = MediaQuery.sizeOf(context), high = (phone.height * .43).clamp(270.0, 470.0), wide = room.maxWidth - 2 * side;
      final size = keep == 0 ? phone : WinnerStand.within(room.maxHeight - 26 - keep, phone, nobody ? 0 : winners.fold(0, (n, s) => n + s.players.length));
      (String, String?) face(Player p) => (p.emoji, p.avatar);
      // A team wins with all of its players.
      List<(String, String?)> all(Standing s) => [for (final p in s.players) face(p)];
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(side, 12, side, 0),
            child: WinnerLights(
              clock: clock,
              plan: plan,
              faces: podium
                  ? WinnerPodium.faces(wide, high, _ranks)
                  : {
                      1: [Offset(wide / 2, size.height * .19)],
                    },
            ),
          ),
          ClipRect(
            clipper: _ShowEdges(clock),
            child: ListView(
              clipBehavior: Clip.none,
              padding: EdgeInsets.fromLTRB(side, 12, side, 4),
              children: [
                if (podium)
                  WinnerPodium(top: ranking.take(3).toList(), ranks: _ranks, plan: plan, clock: clock, high: high)
                else
                  WinnerStand(
                    name: nobody ? 'صفر للكل' : winnerName,
                    people: nobody ? const [] : [for (final s in winners) ...all(s)],
                    rivals: ranking.length > 2 ? const [] : [for (final s in ranking) all(s)],
                    plan: plan,
                    clock: clock,
                    size: size,
                  ),
                const SizedBox(height: 14),
                if (revealed) ...under,
              ],
            ),
          ),
        ],
      );
    },
  );

  /// What comes over all of the screen: the flash of the lights, and confetti
  /// out of two cannons in the upper corners and from behind the winner.
  List<Widget> get overAll => [
    Positioned(
      left: -60,
      right: -60,
      top: -240,
      bottom: -120,
      child: _Flash(clock: clock, at: plan.reveal),
    ),
    Align(alignment: Alignment.topLeft, child: _cannon(_confettiL, pi / 3)),
    Align(alignment: Alignment.topRight, child: _cannon(_confettiR, 2 * pi / 3)),
    Align(
      alignment: const Alignment(0, -.35),
      child: ConfettiWidget(
        confettiController: _confettiC,
        blastDirectionality: BlastDirectionality.explosive,
        numberOfParticles: 40,
        maxBlastForce: 45,
        minBlastForce: 15,
        gravity: .2,
        colors: _colors,
        createParticlePath: _star,
      ),
    ),
  ];

  static const _colors = [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream];

  Widget _cannon(ConfettiController c, double dir) => ConfettiWidget(
    confettiController: c,
    blastDirection: dir,
    emissionFrequency: .08,
    numberOfParticles: 14,
    maxBlastForce: 30,
    minBlastForce: 12,
    gravity: .25,
    colors: _colors,
  );

  static Path _star(Size size) {
    final p = Path();
    final r = size.width / 2;
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5 - pi / 2;
      final rr = i.isEven ? r : r * .45;
      final pt = Offset(r + cos(a) * rr, r + sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }
}

/// The list under the podium ends at سلّوم. What falls and flies in the show
/// comes from over its upper edge, so that one is open until the show is over.
class _ShowEdges extends CustomClipper<Rect> {
  _ShowEdges(this.clock) : super(reclip: clock);
  final Animation<double> clock;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-99, clock.isCompleted ? 0 : -999, size.width + 99, size.height);

  @override
  bool shouldReclip(_ShowEdges old) => old.clock != clock;
}

/// All the lights at once, when the winner is there.
class _Flash extends StatelessWidget {
  const _Flash({required this.clock, required this.at});
  final Animation<double> clock;
  final int at;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: clock,
      builder: (_, _) {
        final t = clock.value, light = t < at - 40 ? 0.0 : .85 * (1 - span(t, at, at + 340, Curves.easeOut));
        return light <= 0
            ? const SizedBox.expand()
            : ColoredBox(
                color: Colors.white.withValues(alpha: light),
                child: const SizedBox.expand(),
              );
      },
    ),
  );
}
