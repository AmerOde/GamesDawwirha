import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/game/game_controller.dart';

void main() {
  test('trivia gets harder through the night', () {
    expect([for (var i = 0; i < 3; i++) GameController.triviaLevel(i, 3)], [1, 2, 3]);
    expect([for (var i = 0; i < 5; i++) GameController.triviaLevel(i, 5)], [1, 1, 2, 3, 3]);
    expect([for (var i = 0; i < 8; i++) GameController.triviaLevel(i, 8)], [1, 1, 1, 2, 2, 3, 3, 3]);
    expect(GameController.triviaLevel(0, 1), 2);
  });

  test('a preferred draw stays within the top rank', () {
    // Ranks: even numbers are "unseen" (rank 1), odd ones seen (rank 0).
    final deck = QuestionDeck<int>(List.generate(10, (i) => i), Random(1), rank: (i) => i.isEven ? 1 : 0);
    // Prefer an odd one: none in the top rank, so an even one comes anyway.
    expect(deck.draw(prefer: (i) => i.isOdd).isEven, isTrue);
    // Prefer 8: it is in the top rank, so it comes.
    expect(deck.draw(prefer: (i) => i == 8), 8);
    final rest = deck.drawMany(8);
    expect(rest.toSet(), hasLength(8), reason: 'nothing dealt twice in one pass');
  });
}
