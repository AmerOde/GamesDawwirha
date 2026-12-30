import 'dart:math';

import '../core/numbers.dart';

/// What comes when in an evening, for a group ([GameController]) and for one
/// player against سلّوم (`SoloController`).
abstract final class Plan {
  /// One of the [types] for each of [count] rounds, never the same one twice in
  /// a row when there is more than one to choose from. With enough rounds, every
  /// type shows up before any repeats.
  static List<T> rounds<T>(int count, Random rnd, List<T> types) {
    final plan = <T>[];
    var bag = <T>[];
    for (var i = 0; i < count; i++) {
      if (bag.isEmpty) bag = [...types]..shuffle(rnd);
      var pick = bag.indexWhere((t) => plan.isEmpty || t != plan.last || types.length == 1);
      if (pick < 0) {
        // Only the last type is left in the bag: refill so it is not repeated.
        bag = [
          ...bag,
          ...([...types]..shuffle(rnd)),
        ];
        pick = bag.indexWhere((t) => t != plan.last);
      }
      plan.add(bag.removeAt(pick));
    }
    return plan;
  }

  /// The trivia level for a round: 1 in the first third of the night, 2 in
  /// the middle, 3 in the last third.
  static int level(int roundIndex, int roundCount) {
    if (roundCount <= 1) return 2;
    final p = roundIndex / (roundCount - 1);
    return p < 1 / 3 ? 1 : (p < 2 / 3 ? 2 : 3);
  }

  /// A wheel comes after every second round ([PartyNumbers.wheelEvery]), but
  /// never after the last: the winner reveal ends the night.
  static bool wheelDue(int roundIndex, int roundCount) => afterWheelRound(roundIndex) && roundIndex < roundCount - 1;

  static bool afterWheelRound(int roundIndex) => (roundIndex + 1) % PartyNumbers.wheelEvery == 0;
}
