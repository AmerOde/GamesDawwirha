import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/tokens.dart';

/// The three stars of a level: their places are there first, then those that
/// were earned slam into them one by one, each with a higher chime and a burst.
class LandingStars extends StatefulWidget {
  const LandingStars(this.stars, {super.key});
  final int stars;

  /// How high all of it is.
  static const high = 104.0;

  @override
  State<LandingStars> createState() => _LandingStarsState();
}

class _LandingStarsState extends State<LandingStars> {
  final _keys = List.generate(3, (_) => GlobalKey());
  final _timers = <Timer>[];

  static Duration _at(int i) => Duration(milliseconds: 350 + 300 * i);
  static const _sounds = [Sound.star1, Sound.star2, Sound.star3], _falling = Duration(milliseconds: 260);

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 3; i++) {
      _timers.add(Timer(_at(i) + _falling, () => _land(i)));
    }
  }

  void _land(int i) {
    if (!mounted) return;
    if (i >= widget.stars) {
      Sfx.instance.play(Sound.tick);
      return;
    }
    Sfx.instance.play(_sounds[i]);
    i == 2 ? Sfx.instance.heavy() : Sfx.instance.light();
    final c = Juice.centerOf(_keys[i]);
    if (c != null) Juice.burst(context, c, colors: const [AppColors.gold, AppColors.orange, AppColors.cream], count: 16 + 6 * i, spread: 90.0 + 25 * i);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LandingStars.high,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          Align(
            alignment: i == 1 ? Alignment.topCenter : Alignment.bottomCenter,
            child: Transform.rotate(
              // The ones at the sides lean outwards. The first one is on the right.
              angle: (1 - i) * .16,
              child: _star(i, i == 1 ? 98 : 74),
            ),
          ),
      ],
    ),
  );

  Widget _star(int i, double size) {
    final place = TokenRow.star(key: _keys[i], size: size, lit: false);
    if (i >= widget.stars) return place;
    return Stack(
      children: [
        place,
        TokenRow.star(size: size)
            .animate(delay: _at(i))
            .fadeIn(duration: 100.ms)
            .scale(begin: const Offset(3, 3), end: const Offset(1, 1), curve: Curves.easeInCubic, duration: _falling)
            .then()
            .shake(hz: 5, rotation: .06, duration: 260.ms)
            .then(delay: (900 + 200 * i).ms)
            .animate(onPlay: (c) => c.repeat(reverse: true))
            .rotate(begin: -.02, end: .02, duration: 1400.ms, curve: Curves.easeInOut),
      ],
    );
  }
}
