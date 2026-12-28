import 'dart:math';

import 'package:flutter/material.dart';

/// The painted places of دوّرها. Each screen picks one and keeps it for
/// the whole segment; [focus] keeps the important part of the picture on
/// screen when BoxFit.cover crops a phone that is taller or wider than 2:3.
enum GameScene {
  /// Indoors with the family: home, brain rounds, the big finish.
  majlis('bg_majlis', Alignment(0, -.1)),

  /// The house courtyard: gathering players, setting up, keeping score, and
  /// the neighbourhood's mysteries.
  courtyard('bg_courtyard', Alignment(0, 0)),

  /// The desert camp by the fire: the loud, physical rounds.
  camp('bg_camp', Alignment(-.15, 0)),

  /// The skyline: playing apart over a call, and the daily puzzle.
  city('bg_city', Alignment(0, -.05)),

  /// حربوق's moonlit fort square: his world's home and level lists.
  harbouq('bg_harbouq_world', Alignment(0, 0)),

  /// حربوق's desk with the evidence board: where the brain games are played.
  investigation('bg_investigation', Alignment(-.25, 0)),

  /// The show stage, with its curtains and golden podium: where the votes are
  /// counted and the big moments happen.
  stage('bg_stage', Alignment.center);

  const GameScene(this.file, this.focus);
  final String file;
  final Alignment focus;

  String get asset => 'assets/images/backgrounds/$file.webp';

  /// Where the point [x], [y] of the picture (0 to 1, across and down) is on a
  /// screen of [size] that it covers. Every scene is painted 2 wide and 3 high.
  Offset on(Size size, double x, double y) {
    final k = max(size.width / 2, size.height / 3);
    final full = Size(2 * k, 3 * k);
    return focus.alongOffset(Offset(size.width - full.width, size.height - full.height)) + Offset(x * full.width, y * full.height);
  }
}

/// How much of the purple veil covers the picture. Text-heavy screens use a
/// stronger veil so Arabic text and buttons keep their contrast.
enum SceneVeil {
  /// Next to none: the stage is painted dark in the middle, where things happen.
  stage(.04),
  soft(.30),
  normal(.42),
  strong(.58);

  const SceneVeil(this.base);

  /// Veil opacity in the middle of the screen; the top and bottom go darker.
  final double base;
}

abstract final class BackgroundTheme {
  /// Deep purple from the brand palette, used for every veil.
  static const overlay = Color(0xFF1E1440);

  /// Dark at the top (titles) and bottom (buttons), lighter in the middle so
  /// the scene still shows.
  static LinearGradient veil(SceneVeil v) {
    final b = v.base;
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        overlay.withValues(alpha: (b + .32).clamp(0, 1)),
        overlay.withValues(alpha: b),
        overlay.withValues(alpha: (b + .06).clamp(0, 1)),
        overlay.withValues(alpha: (b + .42).clamp(0, 1)),
      ],
      stops: const [0, .35, .62, 1],
    );
  }
}
