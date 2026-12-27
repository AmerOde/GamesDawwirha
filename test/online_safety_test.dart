import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';

import 'online_helpers.dart';

/// Answers the running question for [who].
void answer(RoomEngine e, String who, [Object value = 0, int now = 10]) => e.receive(who, {'type': 'answer', 'step': e.state.stepKey, 'value': value}, now);

/// Lets the running question's time run out and opens the next one.
void letPass(RoomEngine e, {List<String> here = const []}) {
  e.tick(1 << 40);
  for (final id in here) {
    e.receive(id, {'type': 'here'}, 1 << 40);
  }
  e.next(0);
}

void main() {
  group('messages from other phones', () {
    const junk = <Map<String, dynamic>>[
      {},
      {'type': 7},
      {'type': 'boom'},
      {'type': 'answer'},
      {'type': 'answer', 'step': '0.0.0'},
      {'type': 'answer', 'step': '0.0.0', 'value': -1},
      {'type': 'answer', 'step': '0.0.0', 'value': 4},
      {'type': 'answer', 'step': '0.0.0', 'value': 1.5},
      {'type': 'answer', 'step': '0.0.0', 'value': 'nobody'},
      {
        'type': 'answer',
        'step': '0.0.0',
        'value': {'a': 1},
      },
      {
        'type': 'answer',
        'step': '0.0.0',
        'value': [0],
      },
      {'type': 'answer', 'step': 0, 'value': 0},
      {'type': 'act'},
      {'type': 'act', 'step': '0.0.0', 'got': 'p1'},
      {'type': 'act', 'step': '0.0.0', 'value': 'x', 'got': 'p1'},
      {'type': 'join', 'name': 7, 'emoji': null},
      {
        'type': 'join',
        'name': ['x'],
        'emoji': 3,
      },
    ];

    test('junk changes nothing and never stops the game', () {
      for (final round in OnlineRound.values) {
        final e = room()..start([round]);
        e.next(0);
        final before = e.state;
        for (final m in junk) {
          e
            ..receive('p1', m, 5)
            ..receive('stranger', m, 5);
        }
        expect(e.state.answered, isEmpty, reason: '$round');
        expect(e.state.prompt!.guessed, isEmpty);
        expect(e.state.prompt!.word, before.prompt!.word);
        expect(e.state.players.length, 3);
        e.tick(1 << 40);
        expect(e.state.phase, RoomPhase.reveal, reason: '$round');
        expect(e.state.gains, isEmpty);
      }
    });

    test('junk in the lobby', () {
      final e = room();
      for (final m in junk) {
        e.receive('p1', m, 0);
      }
      expect(e.state.players.length, 3);
      expect(e.state.player('p1')!.name, 'ضيف'); // they did "join" again, nameless
    });

    test('strangers can’t answer, vote or end a question', () {
      final e = room()..start([OnlineRound.who]);
      e.next(0);
      answer(e, 'stranger', 'h');
      expect(e.state.answered, isEmpty);
      answer(e, 'p1', 'stranger'); // nor be voted for
      expect(e.state.answered, isEmpty);
      answer(e, 'p1', 'h');
      expect(e.state.answered, ['p1']);
    });

    test('the web sends whole numbers as doubles', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      answer(e, 'p1', 2.0);
      expect(e.state.answered, ['p1']);
    });

    test('names become one short line', () {
      expect(cleanName('  أبو   فهد\n'), 'أبو فهد');
      expect(cleanName('سارة\u202Eabc'), 'سارة abc');
      expect(cleanName('x' * 500), 'x' * NameNumbers.player);
      expect(cleanName('س${'\u064B' * 300}').length, lessThanOrEqualTo(NameNumbers.player * 2));
      for (final empty in [null, 5, '', '   ', '\u200E\u200F', '\n\n']) {
        expect(cleanName(empty), 'ضيف', reason: '$empty');
      }
    });

    test('a picture is one emoji, never words', () {
      for (final e in [...playerEmojis, '👨‍👩‍👧', '👍🏽', '🤖']) {
        expect(cleanEmoji(e), e);
      }
      for (final bad in [null, 7, '', 'x', 'كلام', '😎😎', '5', '  ', '!!', '😎' * 30]) {
        expect(cleanEmoji(bad), playerEmojis.first, reason: '$bad');
      }
    });

    test('the eleventh player stays out', () {
      final e = room(players: 10);
      e.receive('p99', {'type': 'join', 'name': 'متأخر', 'emoji': '🐢'}, 0);
      expect(e.state.players.length, OnlineNumbers.maxPlayers);
      expect(e.state.player('p99'), isNull);
    });
  });

  group('players who drop out', () {
    test('after two silent questions nobody waits for them', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      for (var i = 0; i < 2; i++) {
        answer(e, 'h');
        answer(e, 'p1');
        expect(e.state.phase, RoomPhase.question, reason: 'still waiting for p2, question $i');
        letPass(e);
      }
      expect(e.state.away, ['p2']);
      expect(e.state.activeCount, 2);
      answer(e, 'h');
      answer(e, 'p1');
      expect(e.state.phase, RoomPhase.reveal);
      expect(e.state.away, ['p2']);
    });

    test('a phone that is there without an answer is waited for', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      for (var i = 0; i < 4; i++) {
        answer(e, 'h');
        answer(e, 'p1');
        letPass(e, here: ['p2']);
        expect(e.state.away, isEmpty);
      }
    });

    test('one answer brings them back', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      letPass(e, here: ['h', 'p1']);
      letPass(e, here: ['h', 'p1']);
      expect(e.state.away, ['p2']);
      answer(e, 'p2');
      expect(e.state.away, isEmpty);
      expect(e.state.answered, ['p2']);
      answer(e, 'h');
      expect(e.state.phase, RoomPhase.question, reason: 'p1 is still in');
    });

    test('a question the host cut short is not held against anyone', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      for (var i = 0; i < 3; i++) {
        e
          ..next(0) // cut
          ..next(0);
      }
      expect(e.state.away, isEmpty);
    });

    test('leaving mid-game keeps the score and frees the others', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      answer(e, 'p2', e.state.prompt!.answer);
      answer(e, 'h');
      answer(e, 'p1');
      final score = e.state.player('p2')!.score;
      expect(score, greaterThan(0));
      e.next(0);
      answer(e, 'h');
      answer(e, 'p1');
      e.receive('p2', {'type': 'leave'}, 0);
      expect(e.state.phase, RoomPhase.reveal);
      expect(e.state.player('p2')!.score, score);
      expect(e.state.away, ['p2']);
      // Back with the code: in again, same score.
      e.receive('p2', {'type': 'join', 'name': 'لاعب 2', 'emoji': '😎'}, 0);
      expect(e.state.away, isEmpty);
      expect(e.state.player('p2')!.score, score);
    });

    test('an actor who leaves ends the turn; the gone never get one', () {
      final e = room(players: 4)..start([OnlineRound.act]);
      e.next(0);
      final first = e.state.prompt!.actor!;
      if (first != 'h') {
        e.receive(first, {'type': 'leave'}, 0);
        expect(e.state.phase, RoomPhase.reveal);
      }
      final gone = ['p1', 'p2', 'p3'].where((p) => p != first).first;
      e.receive(gone, {'type': 'leave'}, 0);
      final acted = <String>{};
      while (e.state.phase != RoomPhase.scores) {
        if (e.state.phase == RoomPhase.act) acted.add(e.state.prompt!.actor!);
        e.next(0);
      }
      expect(acted, isNot(contains(gone)));
    });

    test('the host never goes: even silent, they run the room', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      e.receive('h', {'type': 'leave'}, 0);
      expect(e.state.player('h'), isNotNull);
      expect(e.state.away, isEmpty);
    });
  });

  group('the host’s phone', () {
    test('while it is away the clock stands still', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      e.pause(5000);
      expect(e.state.hostAway, isTrue);
      e.tick(60000);
      expect(e.state.phase, RoomPhase.question);
      expect(e.left(60000), 10000);
      answer(e, 'p1', e.state.prompt!.answer, 50000); // answered at 5 s on the game's clock
      e.resume(60000);
      expect(e.state.hostAway, isFalse);
      expect(e.left(60000), 10000);
      e.tick(69999);
      expect(e.state.phase, RoomPhase.question);
      e.tick(70000);
      expect(e.state.phase, RoomPhase.reveal);
      expect(e.state.gains, {'p1': RoomEngine.speedPoints(10)});
    });

    test('sharing the code from the lobby is not "away"', () {
      final e = room()..pause(0);
      expect(e.state.hostAway, isFalse);
    });

    test('another game: scores at zero, same people, no old answers', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      final old = e.state.stepKey;
      answer(e, 'p1', e.state.prompt!.answer);
      e.receive('p2', {'type': 'leave'}, 0);
      while (e.state.phase != RoomPhase.finished) {
        e.next(0);
      }
      e.again();
      expect(e.state.phase, RoomPhase.lobby);
      expect(e.state.players.map((p) => p.id), ['h', 'p1']);
      expect(e.state.players.every((p) => p.score == 0), isTrue);
      expect(e.join('new', 'جديد', '🦅'), isTrue);
      e
        ..start([OnlineRound.trivia])
        ..next(0);
      expect(e.state.stepKey, isNot(old));
      e.receive('p1', {'type': 'answer', 'step': old, 'value': 0}, 1);
      expect(e.state.answered, isEmpty);
    });
  });

  group('the state on other phones', () {
    /// Every kind of state a game goes through.
    List<(RoomState, int?)> wholeGame() {
      final e = room()..start(OnlineRound.values);
      final all = [(room().state, null as int?)];
      while (e.state.phase != RoomPhase.finished) {
        all.add((e.state, e.left(1000)));
        switch (e.state.phase) {
          case RoomPhase.question:
            final v = switch (e.state.prompt!.kind) {
              'choice' => e.state.prompt!.answer,
              'vote' => 'p1',
              _ => e.currentCase!.culprit,
            };
            answer(e, 'p1', v);
            all.add((e.state, e.left(1000)));
            answer(e, 'h', v);
            answer(e, 'p2', v);
          case RoomPhase.act:
            final a = e.state.prompt!.actor!;
            e.receive(a, {'type': 'act', 'step': e.state.stepKey, 'value': e.state.prompt!.word, 'got': a == 'h' ? 'p1' : 'h'}, 5);
            all.add((e.state, e.left(1000)));
            e.next(0);
          default:
            e.next(0);
        }
      }
      return all..add((e.state, null));
    }

    test('every state of a game arrives whole', () {
      for (final (s, left) in wholeGame()) {
        final there = RoomState.fromJson(wire(s, left: left));
        expect(there.toJson(), s.toJson());
        expect(there.left, left);
      }
    });

    test('the right answer stays with the host until the reveal', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      final right = e.state.prompt!.answer;
      expect(right, greaterThanOrEqualTo(0));
      expect(RoomState.fromJson(wire(e.state)).prompt!.answer, -1);
      expect(jsonEncode(e.state.toJson()), isNot(contains('"answer"')));
      e.tick(1 << 40);
      expect(RoomState.fromJson(wire(e.state)).prompt!.answer, right);
    });

    RoomTrouble trouble(Map<String, dynamic> j) {
      try {
        RoomState.fromJson(j);
      } on RoomUnreadable catch (e) {
        return e.why;
      }
      fail('read fine');
    }

    test('another version says which side should update', () {
      expect(trouble(wire(room().state)..['proto'] = RoomState.protocol + 1), RoomTrouble.newerHost);
      expect(
        trouble(
          wire(room().state)
            ..['proto'] = 99
            ..['phase'] = 'karaoke',
        ),
        RoomTrouble.newerHost,
      );
      expect(trouble(wire(room().state)..remove('proto')), RoomTrouble.olderHost);
    });

    test('a broken state is refused in one way, and never crashes', () {
      expect(trouble(wire(room().state)..['players'] = <Object>[]), RoomTrouble.garbled);
      expect(trouble(wire(room().state)..['hostId'] = 'nobody'), RoomTrouble.garbled);
      expect(trouble(wire(room().state)..['plan'] = ['brand_new_round']), RoomTrouble.garbled);
      // Every field of every state, missing or with nonsense in it.
      var refused = 0, read = 0;
      for (final (s, left) in wholeGame()) {
        void spoil(Map<String, dynamic> Function(Map<String, dynamic> root) at) {
          final keys = at(wire(s, left: left)).keys.toList();
          for (final k in keys) {
            for (final v in [null, 'x', -7, 3.5, true, <Object>[], <String, Object>{}]) {
              final root = wire(s, left: left);
              at(root)[k] = v;
              try {
                RoomState.fromJson(root);
                read++;
              } on RoomUnreadable {
                refused++;
              }
            }
          }
        }

        spoil((r) => r);
        spoil((r) => (r['players'] as List).first as Map<String, dynamic>);
        if (s.prompt != null) spoil((r) => r['prompt'] as Map<String, dynamic>);
      }
      expect(refused, greaterThan(500));
      expect(read, greaterThan(100));
    });
  });

  group('publishing', () {
    late TestRooms rooms;

    /// Runs [f] on a fake clock with an open room of [n] players.
    void play(void Function(FakeAsync async, RoomHost h, List<RoomClient> friends) f, {int n = 6}) {
      fakeAsync((async) {
        rooms = TestRooms();
        late RoomHost h;
        RoomHost.open(rooms, host, content(), clock: () => async.elapsed.inMilliseconds).then((x) => h = x);
        async.flushMicrotasks();
        final friends = [for (var i = 1; i < n; i++) RoomClient(rooms, h.code, 'p$i')];
        for (final (i, c) in friends.indexed) {
          c.join('لاعب $i', '😎');
          async.elapse(const Duration(seconds: 1));
        }
        expect(h.engine.state.players.length, n);
        f(async, h, friends);
        h.close();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 1));
        expect(async.periodicTimerCount, 0, reason: 'a closed room leaves nothing running');
      });
    }

    test('answers close together go out as one update', () {
      play((async, h, friends) {
        h
          ..start([OnlineRound.trivia])
          ..next();
        async.elapse(const Duration(milliseconds: 100));
        final before = rooms.published.length;
        for (final c in friends.take(4)) {
          c.answer(h.engine.state.stepKey, 0);
          async.elapse(const Duration(milliseconds: 300));
        }
        expect(rooms.published.length, before);
        async.elapse(RoomHost.answeredEvery);
        expect(rooms.published.length, before + 1);
        expect(rooms.published.last['answered'], hasLength(4));
        // The end of the question waits for nobody.
        friends.last.answer(h.engine.state.stepKey, 0);
        h.seat.answer(h.engine.state.stepKey, 0);
        async.flushMicrotasks();
        async.elapse(const Duration(milliseconds: 300));
        expect(rooms.published.last['phase'], 'reveal');
      });
    });

    test('changes made while an update travels go out together, the last one wins', () {
      play((async, h, friends) {
        rooms.delay = const Duration(seconds: 2);
        h.start([OnlineRound.trivia]);
        async.elapse(const Duration(milliseconds: 100));
        final before = rooms.published.length;
        h
          ..next()
          ..next()
          ..next();
        async.elapse(const Duration(seconds: 10));
        expect(rooms.published.length, before + 2);
        expect(rooms.published.last['version'], h.engine.state.version);
      });
    });

    test('without a connection it keeps trying, less and less often, and catches up', () {
      play((async, h, friends) {
        rooms.failing = true;
        h.start([OnlineRound.trivia]);
        async.elapse(const Duration(seconds: 40));
        h.next();
        async.elapse(const Duration(seconds: 1));
        final before = rooms.published.length;
        rooms.failing = false;
        async.elapse(const Duration(seconds: 16));
        expect(rooms.published.length, greaterThan(before));
        expect(rooms.published.last['version'], h.engine.state.version);
      });
    });

    test('an update nobody confirms does not hold up the next for ever', () {
      play((async, h, friends) {
        rooms.delay = const Duration(hours: 1);
        h.start([OnlineRound.trivia]);
        async.elapse(const Duration(seconds: 1));
        rooms.delay = Duration.zero;
        h.next();
        async.elapse(const Duration(seconds: 10));
        expect(rooms.published.last['version'], h.engine.state.version);
        async.elapse(const Duration(hours: 2)); // the late one lands: nothing breaks
      });
    });

    test('a broken inbox is opened again', () {
      fakeAsync((async) {
        rooms = TestRooms()..brokenInbox = StreamController();
        late RoomHost h;
        RoomHost.open(rooms, host, content(), clock: () => async.elapsed.inMilliseconds).then((x) => h = x);
        async.flushMicrotasks();
        rooms.brokenInbox!.addError(StateError('gone'));
        RoomClient(rooms, h.code, 'p1').join('علي', '😎');
        async.elapse(const Duration(seconds: 3));
        expect(h.engine.state.player('p1'), isNotNull);
        h.close();
        async.flushMicrotasks();
      });
    });

    test('a lost connection stops the clock; a hiccup does not', () {
      play((async, h, friends) {
        h
          ..start([OnlineRound.trivia])
          ..next();
        async.elapse(const Duration(seconds: 1));
        rooms.online(false);
        async.elapse(const Duration(seconds: 1));
        rooms.online(true);
        async.elapse(const Duration(seconds: 4));
        expect(h.engine.state.hostAway, isFalse);
        rooms.online(false);
        async.elapse(const Duration(seconds: 60));
        expect(h.engine.state.hostAway, isTrue);
        expect(h.engine.state.phase, RoomPhase.question);
        rooms.online(true);
        async.elapse(const Duration(seconds: 1));
        expect(h.engine.state.hostAway, isFalse);
        // Back from another app while still offline: not back yet.
        rooms.online(false);
        async.elapse(const Duration(seconds: 4));
        h
          ..setAway(true)
          ..setAway(false);
        async.flushMicrotasks();
        expect(h.engine.state.hostAway, isTrue);
      });
    });
  });

  group('what a game costs', () {
    /// Plays a whole game at a human pace and returns what it costs:
    /// (reads, writes, deletes). Every update is read by every other phone;
    /// every message is written, read by the host, and deleted.
    (int, int, int) cost(int n, List<OnlineRound> plan, int seed) {
      final rnd = Random(seed);
      late (int, int, int) out;
      fakeAsync((async) {
        final rooms = TestRooms();
        late RoomHost h;
        RoomHost.open(rooms, host, content(seed), clock: () => async.elapsed.inMilliseconds).then((x) => h = x);
        async.flushMicrotasks();
        final friends = [for (var i = 1; i < n; i++) RoomClient(rooms, h.code, 'p$i')];
        for (final c in friends) {
          c.join('لاعب', '😎');
          async.elapse(Duration(milliseconds: 2000 + rnd.nextInt(8000)));
        }
        h.start(plan);
        while (h.engine.state.phase != RoomPhase.finished) {
          final s = h.engine.state;
          if (s.phase == RoomPhase.question) {
            // Everyone thinks for a while: 2 to 9 s for a question, up to
            // two minutes for a case.
            final most = s.prompt!.kind == 'mystery' ? 90000 : 7000;
            for (final c in [h.seat, ...friends]) {
              final Object v = switch (s.prompt!.kind) {
                'choice' => rnd.nextInt(4),
                'vote' => 'h',
                _ => h.engine.currentCase!.suspects.first.id,
              };
              Timer(Duration(milliseconds: 2000 + rnd.nextInt(most)), () => c.answer(s.stepKey, v));
            }
            async.elapse(Duration(milliseconds: 2000 + most + 1000));
          } else if (s.phase == RoomPhase.act) {
            // Six words in a minute.
            final actor = s.prompt!.actor!;
            final phone = actor == 'h' ? h.seat : friends.firstWhere((c) => c.id == actor);
            for (var w = 0; w < 6; w++) {
              async.elapse(const Duration(seconds: 9));
              phone.act(s.stepKey, h.engine.state.prompt!.word, actor == 'h' ? 'p1' : 'h');
            }
            async.elapse(const Duration(seconds: 10));
          }
          h.next();
          async.elapse(const Duration(seconds: 5));
        }
        final updates = rooms.published.length, messages = rooms.sent.length;
        out = (updates * (n - 1) + messages, updates + messages, messages);
        h.close();
        async.flushMicrotasks();
      });
      return out;
    }

    test('a day on the free plan covers this many games', () {
      // Free each day: 50,000 reads, 20,000 writes, 20,000 deletes.
      int perDay((int, int, int) c) => [50000 ~/ c.$1, 20000 ~/ c.$2, 20000 ~/ c.$3].reduce(min);
      const three = [OnlineRound.trivia, OnlineRound.who, OnlineRound.proverb];
      final table = <String, int>{};
      for (final (plan, atLeast) in [
        // The first version managed 139, 70 and 28; then 90, 45 and 20.
        (three, {4: 200, 6: 135, 10: 65}),
        (OnlineRound.values, {4: 120, 6: 68, 10: 35}),
      ]) {
        for (final n in [4, 6, 10]) {
          final games = [for (var seed = 0; seed < 5; seed++) cost(n, plan, seed)];
          final worst = games.map(perDay).reduce(min);
          final c = games.first;
          table['${plan.length} rounds, $n players: ${c.$1} reads, ${c.$2} writes, ${c.$3} deletes'] = worst;
          expect(worst, greaterThanOrEqualTo(atLeast[n]!), reason: '${plan.length} rounds, $n players');
        }
      }
      table.forEach((k, v) => printOnFailure('$k => $v games a day'));
      // ignore: avoid_print
      if (const bool.fromEnvironment('SHOW_COST')) table.forEach((k, v) => print('$k => $v games a day'));
    });
  });
}
