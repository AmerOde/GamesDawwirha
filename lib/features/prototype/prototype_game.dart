import 'package:flutter/material.dart';

import '../../core/sfx.dart';
import 'demo_data.dart';

/// State of one prototype "سهرة": three demo players take turns answering
/// the demo questions. Step 2 of the build plan replaces this with the real
/// round engine (Riverpod).
class PrototypeGame {
  PrototypeGame() : players = demoPlayers(), questions = [...demoQuestions]..shuffle();

  final List<Player> players;
  final List<TriviaQuestion> questions;
  int index = 0;

  Player get currentPlayer => players[index % players.length];
  TriviaQuestion get currentQuestion => questions[index];
  bool get isLast => index >= questions.length - 1;

  /// Speed scoring (GAME_DESIGN.md §4): faster right answers earn more.
  static int pointsFor(int secondsLeft) => 100 + secondsLeft * 10;

  List<Player> get ranking => [...players]..sort((a, b) => b.score.compareTo(a.score));
}

/// Moves to the next screen with a quick zoom-fade and a whoosh.
void goTo(BuildContext context, Widget screen) {
  Sfx.instance.play(Sound.whoosh);
  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => screen,
      transitionsBuilder: (_, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 1.08, end: 1.0).animate(curved), child: child),
        );
      },
    ),
  );
}
