import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';

List<Player> players(int n) => [
  for (var i = 0; i < n; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i]),
];

QuestionBank bank() {
  final raw = jsonDecode(File('assets/content/trivia_base.json').readAsStringSync()) as Map<String, dynamic>;
  return QuestionBank([for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) TriviaItem.fromJson(j, ContentPack.base)]);
}

void main() {
  group('rules', () {
    test('faster right answers earn more points', () {
      expect(GameController.triviaPoints(15), 250);
      expect(GameController.triviaPoints(0), 100);
    });

    test('rounds never repeat back to back when there is a choice', () {
      final plan = GameController.planRounds(8, Random(1), [RoundType.trivia, RoundType.proverb, RoundType.whoAmongUs]);
      expect(plan, hasLength(8));
      for (var i = 1; i < plan.length; i++) {
        expect(plan[i], isNot(plan[i - 1]));
      }
    });

    test('solo turn order rotates the starting player each round', () {
      final r = players(3);
      expect(GameController.turnOrderFor(r, {}, 0).map((p) => p.id), [1, 2, 3]);
      expect(GameController.turnOrderFor(r, {}, 1).map((p) => p.id), [2, 3, 1]);
    });

    test('team turns alternate between teams and the starting team swaps', () {
      final r = players(5);
      final teams = {1: Team.coffee, 2: Team.tea, 3: Team.coffee, 4: Team.tea, 5: Team.coffee};
      final round0 = GameController.turnOrderFor(r, teams, 0);
      expect(round0.map((p) => teams[p.id]), [Team.coffee, Team.tea, Team.coffee, Team.tea, Team.coffee]);
      final round1 = GameController.turnOrderFor(r, teams, 1);
      expect(teams[round1.first.id], Team.tea);
      expect(round1.toSet(), r.toSet(), reason: 'everyone plays once per round');
    });

    test('random team split is balanced', () {
      final split = GameController.splitTeams(players(7), Random(3));
      final coffee = split.values.where((t) => t == Team.coffee).length;
      expect((coffee - (7 - coffee)).abs(), lessThanOrEqualTo(1));
    });
  });

  group('content', () {
    test('every trivia item is well formed and sourced', () {
      final b = bank();
      expect(b.trivia.length, greaterThanOrEqualTo(40));
      expect(b.trivia.map((q) => q.id).toSet(), hasLength(b.trivia.length), reason: 'ids are unique');
      for (final q in b.trivia) {
        expect(q.wrong, hasLength(3), reason: q.id);
        expect(q.wrong, isNot(contains(q.answer)), reason: q.id);
        expect(q.source, startsWith('https://'), reason: q.id);
      }
    });

    test('a deck does not repeat until it runs out', () {
      final deck = QuestionDeck(List.generate(10, (i) => i), Random(2));
      final first = [for (var i = 0; i < 10; i++) deck.draw()];
      expect(first.toSet(), hasLength(10));
      expect(deck.draw(), isA<int>(), reason: 'reshuffles when empty');
    });
  });

  group('a full سهرة', () {
    test('plays every turn of every round, keeps score, then finishes', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      final r = players(3);
      game.start(
        roster: r,
        settings: const GameSettings(length: GameLength.short),
        teams: const {},
        bank: bank(),
      );

      var turns = 0;
      while (c.read(gameProvider)!.phase != GamePhase.finished) {
        final s = c.read(gameProvider)!;
        switch (s.phase) {
          case GamePhase.roundIntro:
            game.beginRound();
          case GamePhase.passPhone:
            game.beginTurn();
          case GamePhase.turn:
            expect(s.trivia, isNotNull);
            // Player 1 always right with 10s left; the others always wrong.
            game.recordTrivia(correct: s.currentPlayer.id == 1, secondsLeft: 10, millis: 5000);
            game.endTurn();
            turns++;
          case GamePhase.roundScores:
            game.nextRound();
          case GamePhase.finished:
            break;
        }
      }
      final s = c.read(gameProvider)!;
      expect(turns, 3 * 3);
      expect(s.scoreOf(r[0]), 3 * 200);
      expect(s.standings.first.label, r[0].name);
      expect(s.stats[2]!.answered, 3);
      expect(s.stats[2]!.correct, 0);
    });

    test('team scores are the sum of their players', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      final r = players(4);
      final teams = {1: Team.coffee, 2: Team.tea, 3: Team.coffee, 4: Team.tea};
      game.start(
        roster: r,
        settings: const GameSettings(mode: GameMode.teams, length: GameLength.short),
        teams: teams,
        bank: bank(),
      );
      game.beginRound();
      game.beginTurn();
      game.recordTrivia(correct: true, secondsLeft: 0, millis: 1000);
      final s = c.read(gameProvider)!;
      expect(s.standings.firstWhere((x) => x.label == Team.coffee.label).score, 100);
      expect(s.standings.firstWhere((x) => x.label == Team.tea.label).score, 0);
    });
  });

  group('roster', () {
    test('validates names and the 10-player limit', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final roster = c.read(rosterProvider.notifier);
      expect(roster.add('  '), isNotNull);
      expect(roster.add('سعود'), isNull);
      expect(roster.add('سعود'), isNotNull, reason: 'duplicate');
      for (var i = 0; i < 9; i++) {
        expect(roster.add('لاعب $i'), isNull);
      }
      expect(roster.add('زيادة'), isNotNull, reason: 'max 10');
      final list = c.read(rosterProvider);
      expect(list.map((p) => p.emoji).toSet(), hasLength(10), reason: 'everyone gets a different emoji');
    });
  });
}
