import 'dart:math';

import 'package:flutter/material.dart';

import 'art_image.dart';
import 'game_icon.dart';
import 'show_time.dart';

/// The crown comes down from high up on someone's head, and jumps once more.
class FallingCrown extends StatelessWidget {
  const FallingCrown({super.key, required this.clock, required this.lands, required this.wide});

  /// In milliseconds, and when the crown is on.
  final Animation<double> clock;
  final int lands;
  final double wide;

  /// The picture is so much lower than it is wide.
  static const high = .776;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    child: Image(
      image: artFor(context, GameArt.bigCrown, wide: wide),
      width: wide,
      height: wide * high,
      filterQuality: FilterQuality.medium,
    ),
    builder: (_, child) {
      final t = clock.value, fall = span(t, lands - 330, lands, Curves.easeInQuad), hop = sin(span(t, lands, lands + 240) * pi);
      return Opacity(
        opacity: span(t, lands - 330, lands - 250),
        child: Transform.translate(
          offset: Offset(0, -300 * (1 - fall) - 13 * hop),
          child: Transform.rotate(angle: .5 * (1 - fall) + .13 * swing(t, lands, fast: 24, calm: 7), child: child),
        ),
      );
    },
  );
}

/// Something that is hammered on its place at [at]. With [from] under one it
/// jumps up to its size instead.
class Hammered extends StatelessWidget {
  const Hammered({super.key, required this.clock, required this.at, this.from = 2.2, required this.child});

  /// In milliseconds.
  final Animation<double> clock;
  final num at;
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    child: child,
    builder: (_, child) {
      final t = span(clock.value, at - 170, at);
      return Opacity(
        opacity: span(t, 0, .5),
        child: Transform.scale(scale: from + (1 - from) * Curves.easeIn.transform(t) - .08 * swing(clock.value, at, fast: 32, calm: 10), child: child),
      );
    },
  );
}
