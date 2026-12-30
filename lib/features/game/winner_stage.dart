import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/art_image.dart';
import '../../widgets/falling_crown.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/player_bust.dart';
import '../../widgets/show_time.dart';
import '../../widgets/show_title.dart';
import '../../widgets/stage_lights.dart';

/// The last show of a سهرة, in milliseconds: who came third and second step up
/// one after the other, the drum rolls, and with its last beat the winner is
/// there. The crown comes after that.
@immutable
class WinnerPlan {
  const WinnerPlan._(this._up, this.roll);

  /// For a podium with these [ranks] on it. Places that are shared come up
  /// together. Without a podium there is only the drum and the winner.
  factory WinnerPlan(Iterable<int> ranks) {
    final lower = ranks.where((r) => r > 1).toSet().toList()..sort((a, b) => b - a);
    final up = {for (final (i, r) in lower.indexed) r: 800 + 1150 * i};
    final roll = lower.isEmpty ? 450 : up[lower.last]! + 450;
    return WinnerPlan._({...up, 1: roll + 1260}, roll);
  }
  final Map<int, int> _up;

  /// When the drum begins.
  final int roll;

  /// How long someone is on the way up.
  static const rise = 330;

  /// The places under the first, in the order they come up.
  Iterable<int> get lower => _up.keys.where((r) => r > 1);

  /// When whoever has this [rank] is up.
  int up(int rank) => _up[rank]!;
  int get reveal => up(1);
  int get crowned => reveal + 620;
  int get all => reveal + 1700;
}

/// Three on their pedestals, the best in the middle and the highest.
class WinnerPodium extends StatelessWidget {
  const WinnerPodium({super.key, required this.top, required this.ranks, required this.plan, required this.clock, required this.high});

  /// The best three of the table, and the place of each.
  final List<Standing> top;
  final List<int> ranks;
  final WinnerPlan plan;
  final Animation<double> clock;

  /// How much room there is, from over the crown down to the floor.
  final double high;

  /// How high the pedestal of a [rank] is.
  static double _step(int rank) => const [.37, .27, .18][rank - 1];

  /// How high whoever has the place [i] is on it. There is less room for each
  /// of them when they share the first one.
  static double _bust(List<int> ranks, int i) => ranks[i] == 1 ? const [.43, .37, .32][_firsts(ranks) - 1] : .32;
  static int _firsts(List<int> ranks) => ranks.where((r) => r == 1).length;

  /// Who stands where, how far from the left and how wide that is: the second,
  /// the third, and in front of them the first.
  static List<(int, double, double)> _places(List<int> ranks) => switch (_firsts(ranks)) {
    1 => const [(1, 0, .31), (2, .69, .31), (0, .29, .42)],
    2 => const [(2, .7, .3), (1, 0, .37), (0, .35, .37)],
    _ => const [(1, 0, .34), (2, .66, .34), (0, .33, .34)],
  };
  static double _wide(double room, double high) => min(room, high * 1.06);

  /// Where the faces of each rank are, on a podium in a [room] so wide.
  static Map<int, List<Offset>> faces(double room, double high, List<int> ranks) {
    final wide = _wide(room, high), places = <int, List<Offset>>{};
    for (final (i, x, w) in _places(ranks)) {
      (places[ranks[i]] ??= []).add(Offset((room - wide) / 2 + wide * (x + w / 2), high * (1 - _step(ranks[i]) - _bust(ranks, i) * .52)));
    }
    return places;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) {
      final wide = _wide(room.maxWidth, high), from = (room.maxWidth - wide) / 2;
      return SizedBox(
        height: high + GoldLedge.thick,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Whoever comes up comes out of the floor.
            Positioned(
              left: -80,
              right: -80,
              top: -400,
              height: 400 + high + 2,
              child: ClipRect(
                child: Stack(
                  children: [
                    for (final (i, x, w) in _places(ranks)) Positioned(left: 80 + from + wide * x, width: wide * w, bottom: 2, height: high, child: _place(i)),
                  ],
                ),
              ),
            ),
            Positioned(left: from, width: wide, bottom: 0, child: const GoldLedge()),
            Positioned(
              left: 0,
              right: 0,
              bottom: GoldLedge.thick - 2,
              child: Center(
                child: _Drum(clock: clock, plan: plan, size: high * .3),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _place(int i) {
    final row = top[i], rank = ranks[i], at = plan.up(rank), first = rank == 1, beside = first && _firsts(ranks) > 1;
    final step = high * _step(rank), bust = high * _bust(ranks, i), name = high * (first ? .125 : .092);
    return AnimatedBuilder(
      animation: clock,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          if (first)
            Positioned(
              left: bust * -.8,
              right: bust * -.8,
              bottom: step - bust * .75,
              height: bust * 2.5,
              child: Center(child: SunRays(size: bust * 2.5, rays: 16)),
            ),
          Positioned(
            left: -60,
            right: -60,
            bottom: step - 2,
            child: PlayerBust(emoji: row.emoji, avatar: row.avatar, high: bust, flip: i == 2),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: step,
            child: _Pedestal(rank: rank, score: row.score, clock: clock, from: at),
          ),
          // No name reaches under the pedestal of the first, or into another
          // name when there are more of those.
          Positioned(
            left: beside || (!first && i == 2) ? 7 : -4,
            right: beside || (!first && i == 1) ? 7 : -4,
            bottom: step - name * .8,
            height: name * 1.55,
            child: Center(
              child: first ? ShowTitle(row.label, size: name) : ShowTitle.cream(row.label, size: name),
            ),
          ),
          if (first)
            Positioned(
              bottom: step + bust - high * .052,
              child: FallingCrown(clock: clock, lands: plan.crowned, wide: bust * .47),
            ),
        ],
      ),
      builder: (_, child) {
        final t = clock.value, come = span(t, at - WinnerPlan.rise, at, Curves.easeInCubic);
        if (come == 0) return const SizedBox.expand();
        // It stops with a jolt.
        return Transform.translate(offset: Offset(0, high * 1.02 * (1 - come) - 7 * swing(t, at, fast: 26, calm: 8)), child: child);
      },
    );
  }
}

/// What someone stands on: with their medal and their points.
class _Pedestal extends StatelessWidget {
  const _Pedestal({required this.rank, required this.score, required this.clock, required this.from});
  final int rank, score, from;
  final Animation<double> clock;

  static const _metal = [Color(0xFFFFC83D), Color(0xFFC6C1E2), Color(0xFFF0914C)], _ink = Color(0xFF2A0F3A);

  @override
  Widget build(BuildContext context) {
    final color = _metal[rank - 1], light = Color.lerp(color, Colors.white, .5)!, dark = Color.lerp(color, _ink, .32)!;
    return LayoutBuilder(
      builder: (_, c) => Stack(
        children: [
          Positioned.fill(
            top: 8,
            left: 4,
            right: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: _ink, width: 3),
                gradient: LinearGradient(colors: [dark, light, color, dark], stops: const [0, .3, .62, 1]),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 15,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: _ink, width: 3),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, color]),
              ),
            ),
          ),
          Positioned.fill(
            top: 15 + c.maxHeight * .13,
            left: 7,
            right: 7,
            bottom: 5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Flex(
                direction: rank == 1 ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  ArtImage(GameArt.medal(rank)!, width: rank == 1 ? 38 : 28),
                  AnimatedBuilder(
                    animation: clock,
                    builder: (_, _) => Text(
                      '${(score * span(clock.value, from, from + 620, Curves.easeOutCubic)).round()}',
                      style: AppText.logo.copyWith(fontSize: rank == 1 ? 32 : 26, height: 1.1, color: _ink),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The drum: it jumps while it is beaten, and is gone when the winner comes.
class _Drum extends StatelessWidget {
  const _Drum({required this.clock, required this.plan, required this.size});
  final Animation<double> clock;
  final WinnerPlan plan;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    child: ArtImage(GameArt.drum, width: size, height: size),
    builder: (_, child) {
      final t = clock.value, come = span(t, plan.roll - 180, plan.roll, Curves.easeOutBack);
      if (come == 0 || t >= plan.reveal) return SizedBox.square(dimension: size);
      final louder = span(t, plan.roll, plan.reveal), beat = sin((t - plan.roll) / 45 * pi);
      return Transform.translate(
        offset: Offset(0, -size * .06 * beat.abs() * (.4 + louder)),
        child: Transform.rotate(
          angle: .07 * beat * louder,
          child: Transform.scale(alignment: Alignment.bottomCenter, scale: come * (1 + .22 * louder), child: child),
        ),
      );
    },
  );
}

/// The winner alone on the golden edge, or all who share it, side by side.
/// Until the drum has rolled, whoever could be it stands there in the dark:
/// each team by itself.
class WinnerStand extends StatelessWidget {
  const WinnerStand({super.key, required this.name, required this.people, required this.rivals, required this.plan, required this.clock, required this.size});
  final String name;

  /// Emoji and portrait of each. Nobody won when there is no one.
  final List<(String, String?)> people;

  /// Before that: both sides.
  final List<List<(String, String?)>> rivals;
  final WinnerPlan plan;
  final Animation<double> clock;

  /// Of the screen.
  final Size size;

  /// As much of a screen of [size] as makes the stand of [n] winners no higher
  /// than [room]. Under seven tenths of it they would not look like winners.
  static Size within(double room, Size size, int n) => size * ((room - _name) / _above(size, n)).clamp(.7, 1.0);

  /// The ledge and what is under it, and all that is above.
  static const _name = GoldLedge.thick / 2 + _under;
  static double _above(Size size, int n) {
    final high = _highOf(size, n);
    return max((n > _inARow ? high * _step : 0) + high + high * .45 * .52, _highOf(size, 1));
  }

  /// How big each of [n] is.
  double _high(int n) => _highOf(size, n);
  static double _highOf(Size size, int n) => switch (n) {
    0 || 1 => min(size.width * .62, size.height * .27),
    2 => min(size.width * .43, size.height * .22),
    3 => min(size.width * .35, size.height * .18),
    <= _inARow => min(size.width * .3, size.height * .16),
    _ => min(size.width * .27, size.height * .135),
  };

  /// More than that stand in two rows, and the second one on a step so high.
  static const _inARow = 5, _step = .56;

  static const _under = 34.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, room) {
      final high = _high(people.length), crown = high * .45, all = _above(size, people.length);
      return SizedBox(
        height: all + _name,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: _name,
              height: all,
              child: AnimatedBuilder(
                animation: clock,
                child: _winners(room.maxWidth, high, crown),
                builder: (_, child) => clock.value < plan.reveal - 40 ? _dark(room.maxWidth) : child!,
              ),
            ),
            Positioned(bottom: _under, width: min(room.maxWidth, max(high, _high(1)) * 1.3 + (people.length > 1 ? high * .8 : 0)), child: const GoldLedge()),
            // Under them, where the name will be.
            Positioned(
              bottom: _under - 4 - _high(1) * .5,
              child: _Drum(clock: clock, plan: plan, size: _high(1) * .5),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 2 * _under + GoldLedge.thick,
              child: Center(
                child: Hammered(clock: clock, at: plan.reveal + 960, child: ShowTitle(name, size: 58)),
              ),
            ),
          ],
        ),
      );
    },
  );

  /// Their outlines against the light, the first on the right.
  Widget _dark(double room) {
    final two = rivals.length > 1, high = _high(rivals.length) * .92, wide = room / rivals.length;
    return Opacity(
      opacity: span(clock.value, 150, 420),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, side) in rivals.indexed)
            Positioned(
              right: i * wide,
              width: wide,
              bottom: 0,
              height: high,
              child: _group(side, side.length > 1 ? high * .7 : high, flip: two && i == 0),
            ),
        ],
      ),
    );
  }

  /// Where each of a team stands, and how big they are: one in front, and two
  /// more who look over their shoulders.
  static const _together = [
    [(0.0, 1.0)],
    [(.3, .8), (-.3, 1.0)],
    [(0.0, .8), (.37, 1.0), (-.37, 1.0)],
  ];

  Widget _group(List<(String, String?)> side, double high, {required bool flip}) => Stack(
    alignment: Alignment.bottomCenter,
    clipBehavior: Clip.none,
    children: [
      for (final (i, (x, big)) in _together[min(side.length, 3) - 1].indexed.toList().reversed)
        Transform.translate(
          offset: Offset(high * x, 0),
          child: _outline(side[i], high * big, flip: flip),
        ),
    ],
  );

  /// With a thin light around it, so one of them can be told from the next.
  Widget _outline((String, String?) who, double high, {required bool flip}) => Stack(
    alignment: Alignment.bottomCenter,
    clipBehavior: Clip.none,
    children: [
      for (final (big, shade) in const [(1.035, Color(0xFF6B4BB0)), (1.0, Color(0xFF1B0C36))])
        Transform.scale(
          scale: big,
          alignment: Alignment.bottomCenter,
          child: PlayerBust(emoji: who.$1, avatar: who.$2, high: high, flip: flip, shade: shade),
        ),
    ],
  );

  Widget _winners(double room, double high, double crown) {
    final drop = plan.reveal;
    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: [
        if (people.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: high * -.62,
            height: high * 2.3,
            child: OverflowBox(
              minWidth: 0,
              maxWidth: high * 2.3,
              maxHeight: high * 2.3,
              child: Hammered(
                clock: clock,
                at: drop + 160,
                from: .4,
                child: SunRays(size: high * 2.3, rays: 16),
              ),
            ),
          ),
        AnimatedBuilder(
          animation: clock,
          child: people.isEmpty ? ArtImage(GameArt.finjan, height: high * .74) : _row(room, high, crown),
          builder: (_, child) {
            final t = clock.value, come = span(t, drop - 40, drop + 60, Curves.easeOutCubic);
            final blow = swing(t, drop + 60, fast: 26, calm: 7), hit = people.isEmpty ? 0.0 : swing(t, plan.crowned, fast: 30, calm: 9);
            return Transform.scale(
              alignment: Alignment.bottomCenter,
              scaleX: (.5 + .5 * come) * (1 + .08 * blow + .04 * hit),
              scaleY: (.5 + .5 * come) * (1 - .08 * blow - .05 * hit),
              child: child,
            );
          },
        ),
      ],
    );
  }

  /// Side by side, the ones in the middle in front. In two rows every other
  /// one stands behind, so those who play together also stand together.
  Widget _row(double room, double high, double crown) {
    final n = people.length, rows = n > _inARow, up = high * _step, mid = (n - 1) / 2;
    final step = n < 2 ? 0.0 : min(high * (rows ? .42 : .8), (room - high * .96) / (n - 1));
    final order = [for (var i = 0; i < n; i++) i]..sort((a, b) => (b - mid).abs().compareTo((a - mid).abs()));
    Widget one(int i, {required bool behind}) => Positioned(
      left: room / 2 + (i - mid) * step - high * .6,
      width: high * 1.2,
      bottom: behind ? up : 0,
      height: high + crown * .52,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          // The row runs from the right, as the reader does.
          PlayerBust(emoji: people[n - 1 - i].$1, avatar: people[n - 1 - i].$2, high: high),
          Positioned(
            top: 0,
            child: FallingCrown(clock: clock, lands: plan.crowned, wide: crown),
          ),
        ],
      ),
    );
    return SizedBox(
      width: room,
      height: (rows ? up : 0) + high + crown * .52,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (rows) ...[
            for (final i in order)
              if (i.isEven) one(i, behind: true),
            Positioned(left: 0, right: 0, bottom: -4, height: up + GoldLedge.thick / 2 + 4, child: const _Step()),
          ],
          for (final i in order)
            if (!rows || i.isOdd) one(i, behind: false),
        ],
      ),
    );
  }
}

/// What the second row stands on.
class _Step extends StatelessWidget {
  const _Step();

  @override
  Widget build(BuildContext context) => const Stack(
    alignment: Alignment.topCenter,
    children: [
      Positioned.fill(
        top: GoldLedge.thick / 2,
        left: 6,
        right: 6,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.fromBorderSide(BorderSide(color: Color(0xFF2A0F3A), width: 3)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6A3FA8), Color(0xFF3A1A6B)]),
          ),
        ),
      ),
      GoldLedge(),
    ],
  );
}

/// The searchlights look for the winner all over the stage. They stop at
/// whoever comes up, and stay with the first.
class WinnerLights extends StatelessWidget {
  const WinnerLights({super.key, required this.clock, required this.plan, required this.faces});
  final Animation<double> clock;
  final WinnerPlan plan;

  /// Where those of a rank have their faces, on this widget.
  final Map<int, List<Offset>> faces;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _LightsPainter(clock, plan, faces), size: Size.infinite),
  );
}

class _LightsPainter extends CustomPainter {
  _LightsPainter(this.clock, this.plan, this.faces) : super(repaint: clock);
  final Animation<double> clock;
  final WinnerPlan plan;
  final Map<int, List<Offset>> faces;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value, on = span(t, 150, 260);
    if (on == 0) return;
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? -1 : 1;
      // Each goes its own way, and faster while the drum rolls.
      final way = t / 1000 * 1.6 + 3.2 * span(t, plan.roll, plan.reveal, Curves.easeIn);
      var spot = Offset(size.width * (.5 + side * .33 * cos(way * 1.7 + i * .6)), faces[1]!.first.dy + 40 * sin(way * 2.3 + i * 2));
      for (final rank in [...plan.lower, 1]) {
        final who = faces[rank]!, at = plan.up(rank), leaves = rank == 1 ? 0.0 : span(t, at + 380, at + 760, Curves.easeInOut);
        final there = span(t, at - 260, at, Curves.easeInOut) * (1 - leaves);
        spot = Offset.lerp(spot, who[i % who.length], there)!;
      }
      Beam(
        Offset(size.width * (.5 + side * .62), -90),
        spot,
        radius: min(size.width * .27, 130),
        power: on * (.66 - .2 * span(t, plan.reveal, plan.all)),
      ).paint(canvas);
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.clock != clock || old.plan != plan || old.faces != faces;
}
