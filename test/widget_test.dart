import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/core/times.dart';
import 'package:majlis/features/rounds/act/act_turn_view.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/plan.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/game/titles.dart';

import 'content_helpers.dart';

/// A console that says [values].
class _Console implements RemoteSource {
  _Console(this.values);
  final Map<String, String> values;

  @override
  Future<Map<String, String>> fetch() async => values;

  @override
  Stream<void> get changes => const Stream.empty();
}

List<Player> players(int n) => [for (var i = 0; i < n; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])];

/// The app's own content, like QuestionBank.loadBundled.
QuestionBank bank() => QuestionBank({
  for (final kind in ContentKind.values) kind: itemsOf(kind),
  ContentKind.dialects: ContentKind.dialects.read(contentFile('dialects_base.json'), 'base', Random(1)),
});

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
        final plan = Plan.rounds(8, Random(seed), [...GameSettings.allRounds]);
        expect(plan, hasLength(8));
        expect(plan.take(6).toSet(), hasLength(6), reason: 'all six rounds before any repeat');
        for (var i = 1; i < plan.length; i++) {
          expect(plan[i], isNot(plan[i - 1]), reason: 'seed $seed');
        }
      }
    });

    test('the wheel comes after every second round, never after the last', () {
      expect([for (var i = 0; i < 5; i++) Plan.wheelDue(i, 5)], [false, true, false, true, false]);
      expect([for (var i = 0; i < 3; i++) Plan.wheelDue(i, 3)], [false, true, false]);
      expect([for (var i = 0; i < 8; i++) Plan.wheelDue(i, 8)].where((x) => x), hasLength(3));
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
    test('a chosen pack deals its own items before the base ones', () {
      final b = bank();
      int own(ContentKind kind, String pack) => b.of(kind).where((i) => i.pack == pack).length;
      for (final pack in packCards.where((p) => p.on && p.id != ContentPack.baseId)) {
        for (final kind in ContentKind.values.where((k) => pack.has.contains(k.file))) {
          final deck = kind.deckFrom(b, pack: pack.id, rnd: Random(3));
          expect(deck.drawMany(own(kind, pack.id)).every((i) => i.pack == pack.id), isTrue, reason: '${kind.file} ${pack.id}');
          expect(deck.draw().pack, ContentPack.baseId, reason: '${kind.file} ${pack.id}');
        }
      }
      final plain = ContentKind.trivia.deckFrom(b, rnd: Random(3));
      expect(plain.size, own(ContentKind.trivia, ContentPack.baseId), reason: 'the base game never deals pack items');
    });

    test('a deck does not repeat until it runs out', () {
      final deck = QuestionDeck(List.generate(10, (i) => i), Random(2));
      final first = [for (var i = 0; i < 10; i++) deck.draw()];
      expect(first.toSet(), hasLength(10));
      expect(deck.draw(), isA<int>(), reason: 'reshuffles when empty');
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

  group('from afar', () {
    /// A سهرة of four that began while the console said [console].
    ProviderContainer party(Map<String, String> console) {
      final c = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console))]);
      addTearDown(c.dispose);
      c
          .read(gameProvider.notifier)
          .start(
            roster: players(4),
            settings: const GameSettings(length: GameLength.long),
            teams: const {},
            bank: bank(),
          );
      return c;
    }

    test('the console says how long a سهرة is, how long an answer has, and what is in it', () {
      final c = party({
        'rounds_long': '10',
        'trivia_seconds': '20',
        'round_fingers': 'false',
        'round_wheel': 'false',
        'round_duel': 'false',
        'round_bet': 'false',
      });
      final s = c.read(gameProvider)!;
      expect((s.plan.length, s.triviaSeconds), (10, 20));
      expect(s.plan, isNot(contains(RoundType.fingers)));
      var extras = 0;
      playThrough(c, onWheel: (_) => extras++, onDuel: (_) => extras++, onBet: (_) => extras++);
      expect(extras, 0);
    });

    test('nothing changes in the middle of a سهرة', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final c = party(const {});
      final before = c.read(gameProvider)!;
      await c.read(remoteProvider.notifier).follow(_Console({'trivia_seconds': '30', 'rounds_long': '3', 'round_wheel': 'false', 'round_duel': 'false'}));
      expect(c.read(remoteProvider)[Dial.triviaSeconds], 30);
      var (wheels, duels, seconds) = (0, 0, <int>{});
      c.listen(gameProvider, (_, s) => seconds.add(s!.triviaSeconds));
      playThrough(c, onWheel: (_) => wheels++, onDuel: (_) => duels++);
      expect(c.read(gameProvider)!.plan, before.plan);
      expect(seconds, {PartyNumbers.triviaSeconds});
      expect((wheels > 0, duels > 0), (true, true));

      // The next one, right after it, is as the console says.
      c
          .read(gameProvider.notifier)
          .start(
            roster: players(4),
            settings: const GameSettings(length: GameLength.long),
            teams: const {},
            bank: bank(),
          );
      expect((c.read(gameProvider)!.plan.length, c.read(gameProvider)!.triviaSeconds), (3, 30));
    });
  });

  group('تحدي اللهجات', () {
    test('every clip is a question with four choices and one right answer', () {
      final file = contentFile('dialects_base.json');
      final saidIn = <String, Set<String>>{};
      for (final q in ContentKind.dialects.read(file, 'base')) {
        (saidIn[plain(q.text)] ??= {}).add(q.answer);
      }
      expect(saidIn.values.where((dialects) => dialects.length > 1), isNotEmpty, reason: 'or this test says little');
      for (var seed = 0; seed < 20; seed++) {
        for (final q in ContentKind.dialects.read(file, 'base', Random(seed))) {
          expect({q.answer, ...q.wrong}, hasLength(4), reason: q.id);
          expect(q.wrong.where(saidIn[plain(q.text)]!.contains), isEmpty, reason: q.text);
          expect(q.fact, contains('معناها'));
        }
      }
    });

    test('a clip that sounds like another dialect too never has that one as a wrong answer', () {
      final file = contentFile('dialects_base.json');
      final names = {for (final d in file.json.objects('dialects')) d.text('id'): d.text('name')};
      final alike = {
        for (final j in file.json.objects('items'))
          if (j['alike'] != null) j.text('id'): {for (final id in j.texts('alike')) names[id]},
      };
      expect(alike, isNotEmpty);
      for (var seed = 0; seed < 20; seed++) {
        for (final q in ContentKind.dialects.read(file, 'base', Random(seed))) {
          expect(q.wrong.where((w) => alike[q.id]?.contains(w) ?? false), isEmpty, reason: q.id);
        }
      }
    });

    test('a sentence said in more dialects than leave three wrong answers can’t be asked', () {
      final ids = ['a', 'b', 'c', 'd', 'e'];
      final file = ContentFile('dialects_base.json', {
        'dialects': [
          for (final id in ids) {'id': id, 'name': 'لهجة $id'},
        ],
        'items': [
          for (final id in ids) {'id': 'x$id', 'dialect': id, 'text': id.compareTo('d') < 0 ? 'هلا' : 'مرحبا', 'meaning': 'سلام'},
        ],
      });
      expect(ContentKind.dialects.read(file, 'base').map((q) => q.id), ['xd', 'xe']);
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

  group('two players', () {
    test('settings drop what a small group cannot play', () {
      final two = const GameSettings(mode: GameMode.teams).fitTo(2);
      expect(two.mode, GameMode.solo);
      expect(two.rounds, isNot(contains(RoundType.whoAmongUs)));
      expect(two.rounds, containsAll([RoundType.actIt, RoundType.fingers]));
      expect([two.wheel, two.duels, two.bets], [true, false, false]);
      // Only rounds for more than two picked: they still get everything two can play.
      expect(const GameSettings(rounds: {RoundType.whoAmongUs}).fitTo(2).rounds, GameSettings.roundsFor(2));

      expect(const GameSettings().fitTo(3).rounds, GameSettings.allRounds);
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
      final items = bank().of(ContentKind.who).where((w) => w.pack == 'base').toList();
      final old = items.take(items.length - 10).toList();
      final seen = SeenStore.memory(old.map((w) => w.id));
      final deck = QuestionBank.deckFor(items, rnd: Random(4), seen: seen);
      final first = deck.drawMany(10);
      expect(first.every((w) => !old.contains(w)), isTrue, reason: 'the 10 unseen come first');
      expect(items.every((w) => seen.seen(w.id)), isTrue);
      // Everything played: the next game deals what was played the longest ago.
      final again = QuestionBank.deckFor(items, rnd: Random(5), seen: seen).drawMany(10);
      expect(old.take(items.length ~/ 3), containsAll(again));
      expect(again, isNot(old.take(10)), reason: 'but not in the same order');
      expect(seen.turnOf(again.last.id), greaterThan(seen.turnOf(first.last.id)!));
    });

    test('what a pack has of its own is dealt before any base item, played or not', () {
      final items = bank().of(ContentKind.who), own = items.where((w) => w.pack == 'youth').toList();
      final seen = SeenStore.memory(own.map((w) => w.id));
      final deck = QuestionBank.deckFor(items, pack: 'youth', rnd: Random(4), seen: seen);
      expect(deck.drawMany(own.length), unorderedEquals(own));
      expect(deck.draw().pack, 'base');
    });

    for (final pack in packCards.where((p) => p.opens && p.id != ContentPack.baseId)) {
      test('${pack.id}: a whole long سهرة is about nothing else', () {
        final c = ProviderContainer(), seen = SeenStore.memory(), all = bank();
        addTearDown(c.dispose);
        final game = c.read(gameProvider.notifier)
          ..start(
            roster: players(6),
            settings: GameSettings(pack: pack.id, length: GameLength.long),
            teams: const {},
            bank: all,
            theme: pack,
            seen: seen,
          );
        final s = c.read(gameProvider)!;
        expect(s.plan, isNot(contains(RoundType.dialect)));
        for (final t in {...s.plan, RoundType.wheel}) {
          if (t.deals != null) expect(s.saysOf(t), isNotEmpty, reason: '${pack.id}: ${t.name}');
        }
        playThrough(c, onWheel: (_) => game.drawDares(PartyNumbers.wheelDares));
        final played = [
          for (final kind in ContentKind.party)
            for (final item in all.of(kind))
              if (seen.seen(item.id)) item,
        ];
        expect(played.length, greaterThan(40));
        expect({for (final item in played) item.pack}, {pack.id});
      });
    }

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

    test('days in a row are counted the way people say it', () {
      expect(
        [
          for (final n in [2, 3, 10, 11]) daysInARow(n),
        ],
        ['يومين ورا بعض', '3 أيام ورا بعض', '10 أيام ورا بعض', '11 يوم ورا بعض'],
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
          expect(GameController.duelDue(i, n) && Plan.wheelDue(i, n), isFalse);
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
