import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/features/rounds/act_turn_view.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/game/titles.dart';

List<Player> players(int n) => [for (var i = 0; i < n; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])];

/// Every bundled pack's items of one kind, like QuestionBank.loadBundled.
List<T> load<T>(String file, T Function(Map<String, dynamic>, ContentPack) parse) {
  final kind = file.replaceAll('_base.json', '');
  return [
    for (final pack in [ContentPack.base, ...QuestionBank.bundledPacks])
      if (File('assets/content/${kind}_${pack.name}.json').existsSync())
        for (final j
            in ((jsonDecode(File('assets/content/${kind}_${pack.name}.json').readAsStringSync()) as Map<String, dynamic>)['items'] as List)
                .cast<Map<String, dynamic>>())
          parse(j, pack),
  ];
}

QuestionBank bank() => QuestionBank(
  trivia: load('trivia_base.json', TriviaItem.fromJson),
  who: load('who_base.json', WhoItem.fromJson),
  words: load('act_base.json', ActWord.fromJson),
  proverbs: load('proverbs_base.json', ProverbItem.fromJson),
  dares: load('dares_base.json', DareItem.fromJson),
  dialects: QuestionBank.readDialects(ContentFile('dialects_base.json', jsonDecode(File('assets/content/dialects_base.json').readAsStringSync())), Random(1)),
);

/// Plays a whole game with scripted moves; returns the turns played.
int playThrough(ProviderContainer c, {void Function(GameState)? onWheel, void Function(GameState)? onDuel, void Function(GameState)? onBet}) {
  final game = c.read(gameProvider.notifier);
  var turns = 0;
  while (c.read(gameProvider)!.phase != GamePhase.finished) {
    final s = c.read(gameProvider)!;
    switch (s.phase) {
      case GamePhase.roundIntro:
        game.beginRound();
      case GamePhase.passPhone:
        game.beginTurn();
      case GamePhase.turn:
        if (s.round == RoundType.trivia || s.round == RoundType.dialect) {
          expect(s.trivia, isNotNull);
          if (s.round == RoundType.dialect) expect(s.trivia!.audio, isNotNull);
          game.recordTrivia(correct: s.currentPlayer.id == 1, secondsLeft: 10, millis: 5000);
        } else {
          expect(s.round, RoundType.actIt);
          game.drawWord();
          game.recordAct(s.currentPlayer.id == 1 ? 2 : 0);
        }
        game.endTurn();
        turns++;
      case GamePhase.playing:
        if (s.round == RoundType.whoAmongUs) {
          for (final _ in game.drawWho()) {
            // Everyone votes for player 2, who votes for player 1.
            game.recordWho({for (final p in s.roster) p.id: p.id == 2 ? 1 : 2});
          }
        } else if (s.round == RoundType.fingers) {
          for (final f in game.drawFingerGames()) {
            game.recordFinger(f, s.roster.first);
          }
        } else {
          expect(s.round, RoundType.proverb);
          for (final _ in game.drawProverbs()) {
            game.recordProverb(s.roster.first);
          }
        }
        game.finishRound();
      case GamePhase.roundScores:
        game.afterScores();
      case GamePhase.wheel:
        expect(s.wheelPlayer, isNotNull);
        onWheel?.call(s);
        game.recordDare(s.wheelPlayer!, skipped: true);
        game.nextRound();
      case GamePhase.duel:
        expect(s.duel, isNotNull);
        expect(s.trivia, isNotNull);
        onDuel?.call(s);
        // Player 1 wins any duel they are in.
        game.recordDuel(s.duel!.$2.id == 1 ? s.duel!.$2 : s.duel!.$1);
        game.nextRound();
      case GamePhase.bet:
        expect(s.isLastRound, isTrue);
        onBet?.call(s);
        // Everyone bets half on player 1.
        game.placeBets({
          for (final p in s.roster) p.id: Bet(amount: GameController.betChoices(s.scoreOf(p))[s.scoreOf(p) > 0 ? 2 : 0], player: 1, free: s.scoreOf(p) == 0),
        });
      case GamePhase.betReveal:
        game.settleBets();
      case GamePhase.finished:
        break;
    }
  }
  return turns;
}

void main() {
  group('rules', () {
    test('faster right answers earn more points', () {
      expect(GameController.triviaPoints(15), 250);
      expect(GameController.triviaPoints(0), 100);
    });

    test('rounds never repeat back to back, and every type shows up', () {
      for (var seed = 0; seed < 30; seed++) {
        final plan = GameController.planRounds(8, Random(seed));
        expect(plan, hasLength(8));
        expect(plan, isNot(contains(RoundType.wheel)), reason: 'the wheel is an interlude');
        expect(plan.take(5).toSet(), hasLength(5), reason: 'all five rounds before any repeat');
        for (var i = 1; i < plan.length; i++) {
          expect(plan[i], isNot(plan[i - 1]), reason: 'seed $seed');
        }
      }
    });

    test('the wheel comes after every second round, never after the last', () {
      expect([for (var i = 0; i < 5; i++) GameController.wheelDue(i, 5)], [false, true, false, true, false]);
      expect([for (var i = 0; i < 3; i++) GameController.wheelDue(i, 3)], [false, true, false]);
      expect([for (var i = 0; i < 8; i++) GameController.wheelDue(i, 8)].where((x) => x), hasLength(3));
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

  group('مين فينا votes', () {
    test('the majority is chosen and its voters score', () {
      final r = GameController.tallyVotes({1: 2, 2: 3, 3: 2, 4: 2});
      expect(r.chosen, [2]);
      expect(r.counts, {2: 3, 3: 1});
      expect(r.majorityVoters, {1, 3, 4});
      expect(r.top, 3);
      expect(r.total, 4);
    });

    test('a tie exposes both', () {
      final r = GameController.tallyVotes({1: 2, 2: 1, 3: 2, 4: 1});
      expect(r.chosen.toSet(), {1, 2});
      expect(r.majorityVoters, {1, 2, 3, 4});
    });

    test('no agreement: nobody is chosen, nobody scores', () {
      final r = GameController.tallyVotes({1: 2, 2: 3, 3: 1});
      expect(r.chosen, isEmpty);
      expect(r.majorityVoters, isEmpty);
    });
  });

  group('مثّلها tilt', () {
    test('needs to be upright before a gesture counts', () {
      final t = TiltDetector();
      expect(t.feed(9.8), isNull, reason: 'lying flat on the table');
      expect(t.feed(-9.8), isNull);
      expect(t.feed(0.5), isNull);
      expect(t.feed(-8), TiltAction.correct);
      expect(t.feed(-9), isNull, reason: 'still tilted: no double count');
      expect(t.feed(1), isNull);
      expect(t.feed(8), TiltAction.skip);
    });
  });

  group('content', () {
    test('every trivia item is well formed and sourced', () {
      final b = bank();
      expect(b.trivia.length, greaterThanOrEqualTo(200));
      expect(b.trivia.map((q) => q.text).toSet(), hasLength(b.trivia.length), reason: 'questions are unique');
      expect(b.trivia.map((q) => q.id).toSet(), hasLength(b.trivia.length), reason: 'ids are unique');
      for (final q in b.trivia) {
        expect(q.wrong, hasLength(3), reason: q.id);
        expect(q.wrong, isNot(contains(q.answer)), reason: q.id);
        expect(q.source, startsWith('https://'), reason: q.id);
        if (q.category != 'general') expect(q.categoryLabel, isNot(contains('عامة')), reason: 'category ${q.category} has a label');
      }
    });

    test('religious questions are sourced, family-safe and leveled', () {
      final deen = bank().trivia.where((q) => q.religious).toList();
      expect(deen.length, greaterThanOrEqualTo(40));
      for (final q in deen) {
        expect(q.familySafe, isTrue, reason: q.id);
        expect(q.source, startsWith('https://'), reason: q.id);
        expect(q.level, inInclusiveRange(1, 3), reason: q.id);
        expect(q.categoryLabel, contains('دين'), reason: q.id);
      }
    });

    test('a chosen pack deals its own items before the base ones', () {
      final b = bank();
      final ramadan = b.trivia.where((q) => q.pack == ContentPack.ramadan).length;
      expect(ramadan, greaterThanOrEqualTo(30));
      for (final kind in ['who', 'act', 'dares']) {
        expect(File('assets/content/${kind}_ramadan.json').existsSync(), isTrue, reason: kind);
      }
      final deck = QuestionBank.deckFor(b.trivia, const GameSettings(pack: ContentPack.ramadan), Random(3));
      final first = deck.drawMany(ramadan);
      expect(first.every((q) => q.pack == ContentPack.ramadan), isTrue);
      expect(deck.draw().pack, ContentPack.base);
      // The family pack brings proverbs too, and deals them first.
      final family = b.proverbs.where((p) => p.pack == ContentPack.family).length;
      expect(family, greaterThanOrEqualTo(10));
      final proverbs = QuestionBank.deckFor(b.proverbs, const GameSettings(pack: ContentPack.family), Random(5));
      expect(proverbs.drawMany(family).every((p) => p.pack == ContentPack.family), isTrue);
      expect(b.trivia.where((q) => q.pack == ContentPack.family).length, greaterThanOrEqualTo(25));
      for (final pack in [ContentPack.jordan, ContentPack.youth, ContentPack.football]) {
        final own = b.trivia.where((q) => q.pack == pack).length;
        expect(own, greaterThanOrEqualTo(20), reason: pack.name);
        expect(b.who.where((w) => w.pack == pack).length, greaterThanOrEqualTo(30), reason: pack.name);
        expect(b.words.where((w) => w.pack == pack).length, greaterThanOrEqualTo(40), reason: pack.name);
        expect(b.dares.where((d) => d.pack == pack).length, greaterThanOrEqualTo(12), reason: pack.name);
        final d = QuestionBank.deckFor(b.trivia, GameSettings(pack: pack), Random(7));
        expect(d.drawMany(own).every((q) => q.pack == pack), isTrue, reason: pack.name);
      }
      expect(ContentPack.values.where((p) => !p.available), hasLength(4), reason: 'four packs stay locked for later');
      final plain = QuestionBank.deckFor(b.trivia, const GameSettings(), Random(3));
      expect(plain.size, b.trivia.where((q) => q.pack == ContentPack.base).length, reason: 'the base game never deals pack items');
    });

    test('every round has enough unique, non-empty content', () {
      final b = bank();
      void check(String name, List<ContentItem> items, int min, Iterable<String> Function() texts) {
        expect(items.length, greaterThanOrEqualTo(min), reason: name);
        expect(items.map((i) => i.id).toSet(), hasLength(items.length), reason: '$name ids are unique');
        expect(texts().toSet(), hasLength(items.length), reason: '$name texts are unique');
        expect(texts().every((t) => t.trim().isNotEmpty), isTrue, reason: name);
      }

      check('who', b.who, 150, () => b.who.map((w) => w.text));
      check('words', b.words, 200, () => b.words.map((w) => w.text));
      check('proverbs', b.proverbs, 100, () => b.proverbs.map((p) => p.start));
      check('dares', b.dares, 40, () => b.dares.map((d) => d.text));
      for (final p in b.proverbs) {
        expect(p.end.trim(), isNotEmpty, reason: p.id);
        expect(p.meaning.trim(), isNotEmpty, reason: p.id);
        expect(['gulf', 'levant', 'common'], contains(p.region), reason: p.id);
      }
      for (final w in b.who) {
        expect(w.text, endsWith('؟'), reason: w.id);
      }
    });

    test('a deck does not repeat until it runs out', () {
      final deck = QuestionDeck(List.generate(10, (i) => i), Random(2));
      final first = [for (var i = 0; i < 10; i++) deck.draw()];
      expect(first.toSet(), hasLength(10));
      expect(deck.draw(), isA<int>(), reason: 'reshuffles when empty');
    });

    test('act words all have a category label', () {
      for (final w in bank().words) {
        if (w.category != 'life') expect(w.categoryLabel, isNot(contains('من الحياة')), reason: 'category ${w.category}');
      }
    });
  });

  group('choosing rounds', () {
    test('only the chosen round types are played, and the wheel can be off', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      const settings = GameSettings(length: GameLength.long, rounds: {RoundType.whoAmongUs, RoundType.trivia}, wheel: false);
      c.read(gameProvider.notifier).start(roster: players(3), settings: settings, teams: const {}, bank: bank());
      expect(c.read(gameProvider)!.plan.toSet(), {RoundType.whoAmongUs, RoundType.trivia});
      var wheels = 0;
      playThrough(c, onWheel: (_) => wheels++);
      expect(wheels, 0);
    });

    test('a single round type fills the whole سهرة', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c
          .read(gameProvider.notifier)
          .start(
            roster: players(3),
            settings: const GameSettings(rounds: {RoundType.proverb}),
            teams: const {},
            bank: bank(),
          );
      expect(c.read(gameProvider)!.plan, everyElement(RoundType.proverb));
    });

    test('the last round type cannot be turned off', () {
      const one = GameSettings(rounds: {RoundType.actIt});
      expect(one.toggleRound(RoundType.actIt).rounds, {RoundType.actIt});
      expect(one.toggleRound(RoundType.trivia).rounds, {RoundType.actIt, RoundType.trivia});
      expect(const GameSettings().toggleRound(RoundType.trivia).rounds, hasLength(GameSettings.allRounds.length - 1));
    });
  });

  group('تحدي اللهجات', () {
    test('every clip is a fair four-choice question with its audio file', () {
      final items = bank().dialects;
      expect(items, isNotEmpty);
      for (final q in items) {
        final choices = {q.answer, ...q.wrong};
        expect(choices, hasLength(4), reason: q.id);
        expect(File('assets/${q.audio}').existsSync(), isTrue, reason: q.audio);
        expect(q.fact, contains('معناها'));
      }
    });

    test('a dialect-only سهرة deals a clip every turn', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c
          .read(gameProvider.notifier)
          .start(
            roster: players(3),
            settings: const GameSettings(rounds: {RoundType.dialect}),
            teams: const {},
            bank: bank(),
          );
      expect(c.read(gameProvider)!.plan, everyElement(RoundType.dialect));
      // playThrough checks each dialect turn has a clip to play.
      expect(playThrough(c), greaterThan(0));
    });
  });

  group('alone or two', () {
    test('settings drop what a small group cannot play', () {
      final solo = const GameSettings(mode: GameMode.teams).fitTo(1);
      expect(solo.rounds, {RoundType.proverb, RoundType.trivia, RoundType.dialect});
      expect(solo.mode, GameMode.solo);
      expect([solo.wheel, solo.duels, solo.bets], [false, false, false]);
      // Only group rounds picked: alone you still get every solo round.
      expect(const GameSettings(rounds: {RoundType.whoAmongUs}).fitTo(1).rounds, GameSettings.roundsFor(1));

      final two = const GameSettings().fitTo(2);
      expect(two.rounds, isNot(contains(RoundType.whoAmongUs)));
      expect(two.rounds, containsAll([RoundType.actIt, RoundType.fingers]));
      expect([two.wheel, two.duels, two.bets], [true, false, false]);

      expect(const GameSettings().fitTo(3).rounds, GameSettings.allRounds);
    });

    test('a player alone skips the hand-off and gets a full round of questions', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      game.start(
        roster: players(1),
        settings: const GameSettings(length: GameLength.short),
        teams: const {},
        bank: bank(),
      );
      final s = c.read(gameProvider)!;
      expect(GameSettings.roundsFor(1), containsAll(s.plan));
      expect(s.turnOrder, hasLength(PartyNumbers.soloTurns));
      if (s.round.perTurn) {
        game.beginRound();
        expect(c.read(gameProvider)!.phase, GamePhase.turn);
      }
      playThrough(c);
      expect(c.read(gameProvider)!.phase, GamePhase.finished);
    });

    test('two players take two turns each', () {
      expect(GameController.turnOrderFor(players(2), const {}, 0).map((p) => p.id), [1, 2, 1, 2]);
      expect(GameController.turnOrderFor(players(2), const {}, 1).map((p) => p.id), [2, 1, 2, 1]);
      expect(GameController.turnOrderFor(players(3), const {}, 0), hasLength(3));
    });

    test('a new player can come with a picked portrait or emoji', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final roster = c.read(rosterProvider.notifier);
      expect(roster.add('أ', avatar: playerAvatars[5]), isNull);
      expect(c.read(rosterProvider).last.avatar, playerAvatars[5]);
      expect(roster.add('ب', emoji: '🐎'), isNull);
      expect(c.read(rosterProvider).last.avatar, isNull);
      expect(c.read(rosterProvider).last.emoji, '🐎');
      // A portrait someone already has falls back to a free one.
      expect(roster.add('ج', avatar: playerAvatars[5]), isNull);
      expect(c.read(rosterProvider).last.avatar, isNot(playerAvatars[5]));
      expect(c.read(rosterProvider).last.avatar, isNotNull);
    });
  });

  group('never boring', () {
    test('content not seen on this phone comes first, and is remembered', () {
      final items = bank().who.where((w) => w.pack == ContentPack.base).toList();
      final old = items.take(items.length - 10).toList();
      final seen = SeenStore.memory(old.map((w) => w.id));
      final deck = QuestionBank.deckFor(items, const GameSettings(), Random(4), seen);
      final first = deck.drawMany(10);
      expect(first.every((w) => !old.contains(w)), isTrue, reason: 'the 10 unseen come first');
      expect(items.every((w) => seen.seen(w.id)), isTrue);
      // Everything seen: the next game starts a fresh cycle.
      QuestionBank.deckFor(items, const GameSettings(), Random(4), seen);
      expect(items.any((w) => seen.seen(w.id)), isFalse);
    });

    test('exactly one golden question per trivia round, worth double', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      game.start(
        roster: players(5),
        settings: const GameSettings(length: GameLength.long),
        teams: const {},
        bank: bank(),
      );
      while (c.read(gameProvider)!.round != RoundType.trivia) {
        game.nextRound();
      }
      expect(c.read(gameProvider)!.multiplier, 1);
      game.beginRound();
      var golden = 0;
      for (var i = 0; i < 5; i++) {
        game.beginTurn();
        final s = c.read(gameProvider)!;
        final points = game.recordTrivia(correct: true, secondsLeft: 5, millis: 1000);
        if (s.golden) golden++;
        expect(points, GameController.triviaPoints(5) * (s.golden ? 2 : 1));
        game.endTurn();
      }
      expect(golden, 1);
    });

    test('the last round counts double; a مثّلها twist pays more', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      game.start(
        roster: players(3),
        settings: const GameSettings(length: GameLength.long),
        teams: const {},
        bank: bank(),
      );
      while (!c.read(gameProvider)!.isLastRound) {
        game.nextRound();
      }
      expect(c.read(gameProvider)!.multiplier, 2);
      expect(game.recordProverb(players(3).first), PartyNumbers.proverbPoints * 2);

      var twists = 0;
      for (var round = 0; round < 40; round++) {
        game.start(
          roster: players(3),
          settings: const GameSettings(length: GameLength.long),
          teams: const {},
          bank: bank(),
        );
        while (c.read(gameProvider)!.round != RoundType.actIt) {
          game.nextRound();
        }
        game.beginRound();
        game.beginTurn();
        final s = c.read(gameProvider)!;
        final per = s.twist == null ? PartyNumbers.actPoints : PartyNumbers.twistPoints;
        expect(game.recordAct(2), 2 * per * s.multiplier);
        if (s.twist != null) twists++;
      }
      expect(twists, inInclusiveRange(5, 30), reason: 'about 40% of turns');
    });
  });

  group('a full سهرة', () {
    test('plays every round type and the wheel, then finishes', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final r = players(3);
      c
          .read(gameProvider.notifier)
          .start(
            roster: r,
            settings: const GameSettings(length: GameLength.long),
            teams: const {},
            bank: bank(),
          );
      final plan = c.read(gameProvider)!.plan;
      expect(plan.toSet(), hasLength(GameSettings.allRounds.length));

      var wheels = 0, duels = 0, bets = 0;
      final turns = playThrough(c, onWheel: (_) => wheels++, onDuel: (_) => duels++, onBet: (_) => bets++);
      final s = c.read(gameProvider)!;
      expect(wheels, 3);
      expect(duels, 3, reason: 'after rounds 3, 5 and 7');
      expect(bets, 1);
      expect(s.stats[1]!.betsWon, 1, reason: 'player 1 won the last round');
      expect(s.stats[1]!.fingersWon, 4 * plan.where((t) => t == RoundType.fingers).length);
      expect(turns, 3 * plan.where((t) => t.perTurn).length);
      expect(s.standings.first.label, r[0].name, reason: 'player 1 wins every scripted round');
      final who = plan.where((t) => t == RoundType.whoAmongUs).length;
      expect(s.stats[2]!.votesReceived, who * PartyNumbers.whoQuestions * 2);
      expect(s.stats[3]!.majorityVotes, who * PartyNumbers.whoQuestions);
      expect(s.stats.values.fold(0, (a, b) => a + b.daresSkipped), 3);
      expect(s.stats.values.every((st) => st.score >= 0), isTrue);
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
      game.recordProverb(r[2]);
      final s = c.read(gameProvider)!;
      expect(s.standings.firstWhere((x) => x.label == Team.coffee.label).score, PartyNumbers.proverbPoints);
      expect(s.standings.firstWhere((x) => x.label == Team.tea.label).score, 0);
    });

    test('the lowest scorer spins the wheel; أعفيني costs points but never goes below zero', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      final r = players(3);
      game.start(roster: r, settings: const GameSettings(), teams: const {}, bank: bank());
      game.recordProverb(r[0]);
      game.recordProverb(r[2]);
      final s = c.read(gameProvider)!;
      expect(GameController.wheelSpinner(s, Random(1)), r[1]);
      game.recordDare(r[0], skipped: true);
      game.recordDare(r[1], skipped: true);
      final after = c.read(gameProvider)!;
      expect(after.scoreOf(r[0]), PartyNumbers.proverbPoints - PartyNumbers.skipDareCost);
      expect(after.scoreOf(r[1]), 0);
    });
  });

  group('result card titles', () {
    GameState withStats(Map<int, PlayerStats> stats) {
      final r = players(4);
      return GameState(
        settings: const GameSettings(),
        roster: r,
        teams: const {},
        stats: stats,
        plan: const [RoundType.trivia],
        roundIndex: 0,
        turnOrder: r,
        turnIndex: 0,
        phase: GamePhase.finished,
      );
    }

    test('titles go to the right players, one each when possible', () {
      final g = withStats({
        1: const PlayerStats(votesReceived: 5, correct: 3, answered: 3, answerMillis: 6000),
        2: const PlayerStats(votesReceived: 1, wordsGuessed: 4, answered: 3, correct: 1, answerMillis: 27000),
        3: const PlayerStats(majorityVotes: 3, correct: 3, answered: 3, answerMillis: 9000),
        4: const PlayerStats(),
      });
      final t = {for (final x in awardTitles(g, max: 10)) x.name: x.player.id};
      expect(t['نجم الفضايح'], 1);
      expect(t['نجم التمثيل'], 2);
      expect(t['العقل المدبّر'], 3, reason: 'tie on 3 correct: the player without a title gets it');
      expect(t['السلحفاة'], 2, reason: 'the only slow one may get a second title');
    });

    test('nothing to brag about: no titles', () {
      final g = withStats({for (var i = 1; i <= 4; i++) i: const PlayerStats()});
      expect(awardTitles(g), isEmpty);
    });

    test('card date uses Gulf month names', () {
      expect(cardDate(DateTime(2026, 12, 9)), '9 ديسمبر 2026');
      expect(
        [
          for (final n in [1, 2, 5, 11]) count(n, 'كلمة', 'كلمتين', 'كلمات'),
        ],
        ['كلمة', 'كلمتين', '5 كلمات', '11 كلمة'],
      );
    });
  });

  group('✋ ⚔️ 💰', () {
    GameState at(List<Player> r, Map<int, int> scores, {Map<int, Team> teams = const {}, Map<int, Bet> bets = const {}, Map<int, int> base = const {}}) =>
        GameState(
          settings: GameSettings(mode: teams.isEmpty ? GameMode.solo : GameMode.teams),
          roster: r,
          teams: teams,
          stats: {for (final p in r) p.id: PlayerStats(score: scores[p.id] ?? 0)},
          plan: const [RoundType.trivia, RoundType.proverb],
          roundIndex: 1,
          turnOrder: r,
          turnIndex: 0,
          phase: GamePhase.betReveal,
          bets: bets,
          betBase: base,
        );

    test('a ✋ round starts with ⚡ and has four challenges; points double in the last round', () {
      for (var seed = 0; seed < 10; seed++) {
        final g = GameController.fingerGamesFor(Random(seed));
        expect(g, hasLength(4));
        expect(g.first, FingerGame.reaction);
        expect(g, containsAll([FingerGame.bomb, FingerGame.luck]));
      }
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final game = c.read(gameProvider.notifier);
      final r = players(3);
      game.start(roster: r, settings: const GameSettings(), teams: const {}, bank: bank());
      expect(game.recordFinger(FingerGame.bomb, r[0]), 150);
      expect(game.recordFinger(FingerGame.luck, null), 0);
      while (!c.read(gameProvider)!.isLastRound) {
        game.nextRound();
      }
      expect(game.recordFinger(FingerGame.luck, r[1]), 200);
      expect(c.read(gameProvider)!.stats[1]!.fingersWon, 1);
    });

    test('⚔️ comes after the rounds the wheel skips, never with it or after the last', () {
      List<int> due(int n) => [
        for (var i = 0; i < n; i++)
          if (GameController.duelDue(i, n)) i,
      ];
      expect(due(3), [0]);
      expect(due(5), [2]);
      expect(due(8), [2, 4, 6]);
      for (final n in [3, 5, 8]) {
        for (var i = 0; i < n; i++) {
          expect(GameController.duelDue(i, n) && GameController.wheelDue(i, n), isFalse);
        }
      }
    });

    test('⚔️ pairs the closest scores, across teams in team mode', () {
      final r = players(4);
      expect(GameController.duelPair(at(r, {1: 500, 2: 100, 3: 460, 4: 0}), Random(1)), (r[0], r[2]));
      final teams = {1: Team.coffee, 2: Team.coffee, 3: Team.tea, 4: Team.tea};
      final pair = GameController.duelPair(at(r, {1: 500, 2: 480, 3: 100, 4: 470}, teams: teams), Random(1));
      expect(teams[pair.$1.id], isNot(teams[pair.$2.id]));
      expect({pair.$1, pair.$2}, {r[1], r[3]});
    });

    test('⚔️ the winner takes 100 from the other, who never goes below zero', () {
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
      game.recordProverb(r[0]);
      game.finishRound();
      game.afterScores();
      final s = c.read(gameProvider)!;
      expect(s.phase, GamePhase.duel, reason: 'a short night has its duel after round 1');
      final (a, b) = s.duel!;
      final winner = s.scoreOf(a) == 0 ? a : b;
      final loser = winner == a ? b : a;
      final before = s.scoreOf(loser);
      game.recordDuel(winner);
      final after = c.read(gameProvider)!;
      expect(after.scoreOf(winner), s.scoreOf(winner) + PartyNumbers.duelPoints);
      expect(after.scoreOf(loser), max(0, before - PartyNumbers.duelPoints));
      expect(after.stats[winner.id]!.duelsWon, 1);
    });

    test('💰 bet choices: none, a quarter, half or all; a free bet with no points', () {
      expect(GameController.betChoices(0), [PartyNumbers.freeBet]);
      expect(GameController.betChoices(400), [0, 100, 200, 400]);
      expect(GameController.betChoices(150), [0, 40, 80, 150]);
    });

    test('💰 bets win their amount, lose it, or (free) cannot lose', () {
      final r = players(4);
      final base = {1: 300, 2: 200, 3: 0, 4: 100};
      final bets = {
        1: const Bet(amount: 150, player: 2),
        2: const Bet(amount: 200, player: 2),
        3: const Bet(amount: 100, player: 1, free: true),
        4: const Bet(amount: 0, player: 1),
      };
      // Player 2 scores the most in the last round.
      final g = at(r, {1: 400, 2: 500, 3: 0, 4: 100}, bets: bets, base: base);
      expect(GameController.lastRoundWinners(g).players, {2});
      expect(GameController.betOutcome(g), {1: 150, 2: 200, 3: 0, 4: 0});
      // Nobody scored: every bet is called off.
      final dull = at(r, base, bets: bets, base: base);
      expect(GameController.betOutcome(dull).values, everyElement(0));
    });

    test('💰 team bets follow the team that won the last round', () {
      final r = players(4);
      final teams = {1: Team.coffee, 2: Team.coffee, 3: Team.tea, 4: Team.tea};
      final g = at(
        r,
        {1: 100, 2: 100, 3: 300, 4: 100},
        teams: teams,
        base: {1: 0, 2: 0, 3: 0, 4: 0},
        bets: {
          1: const Bet(amount: 50, team: Team.coffee),
          3: const Bet(amount: 300, team: Team.tea),
        },
      );
      expect(GameController.lastRoundWinners(g).teams, {Team.tea});
      expect(GameController.betOutcome(g), {1: -50, 3: 300});
    });

    test('💰 bets come before the last round only when on, and get revealed after it', () {
      for (final on in [true, false]) {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final game = c.read(gameProvider.notifier);
        final r = players(3);
        game.start(
          roster: r,
          settings: GameSettings(length: GameLength.short, bets: on),
          teams: const {},
          bank: bank(),
        );
        game.nextRound();
        expect(c.read(gameProvider)!.phase, GamePhase.roundIntro);
        game.nextRound();
        expect(c.read(gameProvider)!.phase, on ? GamePhase.bet : GamePhase.roundIntro);
        if (!on) continue;
        game.placeBets({1: const Bet(amount: 100, player: 1, free: true)});
        expect(c.read(gameProvider)!.phase, GamePhase.roundIntro);
        game.recordProverb(r[0]);
        game.finishRound();
        expect(c.read(gameProvider)!.phase, GamePhase.betReveal);
        game.settleBets();
        final s = c.read(gameProvider)!;
        expect(s.phase, GamePhase.finished);
        expect(s.scoreOf(r[0]), PartyNumbers.proverbPoints * 2 + 100);
      }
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
