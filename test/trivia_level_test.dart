import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/game/plan.dart';

void main() {
  test('trivia gets harder through the night', () {
    expect([for (var i = 0; i < 3; i++) Plan.level(i, 3)], [1, 2, 3]);
    expect([for (var i = 0; i < 5; i++) Plan.level(i, 5)], [1, 1, 2, 3, 3]);
    expect([for (var i = 0; i < 8; i++) Plan.level(i, 8)], [1, 1, 1, 2, 2, 3, 3, 3]);
    expect(Plan.level(0, 1), 2);
  });

  test('what comes next can be looked at, and one of it taken', () {
    final seen = <int>[];
    final deck = QuestionDeck<int>(List.generate(5, (i) => i), Random(1), onDraw: seen.add);
    final next = deck.next(3);
    expect(next.toSet(), {0, 1, 2, 3, 4}, reason: 'all of them are as good');
    expect(deck.next(3), next, reason: 'looking deals nothing');
    expect(seen, isEmpty);
    expect(deck.take(next[1]), next[1]);
    expect(seen, [next[1]]);
    expect(deck.drawMany(4), allOf(hasLength(4), isNot(contains(next[1]))));
    expect(deck.next(9).toSet(), {0, 1, 2, 3, 4}, reason: 'shuffled again, all of it');
    // With ranks only the best ones, unless they are too few to pick from.
    final ranked = QuestionDeck<int>(List.generate(6, (i) => i), Random(1), rank: (i) => i < 2 ? 1 : 0);
    expect(ranked.next(2).toSet(), {0, 1});
    expect(ranked.next(3), allOf(hasLength(3), containsAll([0, 1])));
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
