import 'package:flutter/widgets.dart';

import '../harbouq_game.dart';

/// What every challenge has, whatever the game.
abstract class HarbouqChallenge {
  String get id;

  /// Shown after the answer: why it is right.
  String get explanation;

  /// Given one at a time when the player asks; may be empty.
  List<String> get hints;

  /// Hard challenges get حربوق's "only a genius" line when solved.
  bool get hard => false;
}

/// Lets a game's view report back to the play screen.
class ChallengeHandle {
  ChallengeHandle({required this.answer, required this.answered, this.room = double.infinity, this.place});

  /// Call once with whether the player got it right.
  final void Function(bool correct) answer;

  /// True after the answer, so the view can show the right one and lock taps.
  final bool answered;

  /// How high the view can be with all of it in sight, while it is played.
  final double room;

  /// For the piece that was the right answer: it is brought into sight then.
  final GlobalKey? place;
}

/// One game: how to read its challenges and how to draw one.
/// Each game keeps its own mechanics; the play screen runs the rest
/// (time, hints, scoring, feedback, saving).
abstract class GameSpec<C extends HarbouqChallenge> {
  const GameSpec();

  HarbouqGame get game;

  C parse(Map<String, dynamic> json);

  Widget build(BuildContext context, C challenge, ChallengeHandle handle);
}
