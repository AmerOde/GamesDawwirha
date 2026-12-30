import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/online/room_backend.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';
import 'package:majlis/widgets/code_tiles.dart';

import 'online_helpers.dart';
import 'party_helpers.dart' show wholeBank;

void main() {
  group('lobby', () {
    test('players join, get their own color, and can rejoin', () {
      final e = room();
      expect(e.state.players.length, 3);
      expect(e.state.players.map((p) => p.color).toSet().length, 3);
      e.join('p1', 'علي', '🦅');
      expect(e.state.players.length, 3);
      expect(e.state.player('p1')!.name, 'علي');
    });

    test('nobody new joins after the start, and the host needs one friend', () {
      final solo = RoomEngine(code: '1', host: host, content: content());
      expect(solo.canStart, isFalse);
      final e = room()..start([OnlineRound.trivia]);
      expect(e.join('late', 'متأخر', '🐢'), isFalse);
      expect(e.state.phase, RoomPhase.intro);
    });

    test('leaving in the lobby; the host never leaves', () {
      final e = room()
        ..leave('p1')
        ..leave('h');
      expect(e.state.players.map((p) => p.id), ['h', 'p2']);
    });
  });

  group('trivia', () {
    test('faster right answers win more; the round ends once everyone answered', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      expect(e.state.phase, RoomPhase.question);
      final p = e.state.prompt!;
      expect(p.options.length, 4);
      final key = e.state.stepKey;
      final wrong = (p.answer + 1) % 4;
      e.receive('h', {'type': 'answer', 'step': key, 'value': p.answer}, 2000);
      e.receive('p1', {'type': 'answer', 'step': key, 'value': p.answer}, 9000);
      expect(e.state.answered, ['h', 'p1']);
      expect(e.state.phase, RoomPhase.question);
      e.receive('p2', {'type': 'answer', 'step': key, 'value': wrong}, 9500);
      expect(e.state.phase, RoomPhase.reveal);
      expect(e.state.gains, {'h': RoomEngine.speedPoints(13), 'p1': RoomEngine.speedPoints(6)});
      expect(e.state.picks['p2'], wrong);
      expect(e.state.player('h')!.score, 230);
    });

    test('answers to an old question, or twice, do not count', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      final p = e.state.prompt!;
      e.receive('h', {'type': 'answer', 'step': 'old', 'value': p.answer}, 100);
      e.receive('p1', {'type': 'answer', 'step': e.state.stepKey, 'value': 0}, 100);
      e.receive('p1', {'type': 'answer', 'step': e.state.stepKey, 'value': 1}, 200);
      expect(e.state.answered, ['p1']);
    });

    test('time runs out; then five questions, the scores, the end', () {
      final e = room()..start([OnlineRound.trivia]);
      e.next(0);
      e.tick(14999);
      expect(e.state.phase, RoomPhase.question);
      e.tick(15000);
      expect(e.state.phase, RoomPhase.reveal);
      expect(e.state.gains, isEmpty);
      for (var i = 1; i < OnlineNumbers.triviaQuestions; i++) {
        e.next(0);
        expect(e.state.step, i);
        e.tick(99999);
      }
      e.next(0);
      expect(e.state.phase, RoomPhase.scores);
      e.next(0);
      expect(e.state.phase, RoomPhase.finished);
    });
  });

  test('proverbs: four different endings, one right', () {
    final e = room()..start([OnlineRound.proverb]);
    e.next(0);
    final p = e.state.prompt!;
    expect(p.options.toSet().length, 4);
    expect(p.answer, inInclusiveRange(0, 3));
  });

  test('the wrong endings are from sayings of the same kind, and then from the others', () {
    final all = wholeBank.of(ContentKind.proverbs), content = RoomContent(bank: wholeBank, cases: cases, rnd: Random(1));
    for (final region in ProverbItem.regions.keys) {
      final same = all.where((p) => p.region == region).toList(), p = same.first;
      final ends = content.otherEnds(p, OnlineNumbers.options - 1);
      expect(ends.toSet(), hasLength(OnlineNumbers.options - 1), reason: region);
      expect(ends, isNot(contains(p.end)), reason: region);
      expect({for (final p in same) p.end}, containsAll(ends), reason: region);
    }
    ProverbItem said(int i, String region) => ProverbItem(id: '$i', region: region, start: 'أول $i', end: 'آخر $i', meaning: 'معنى', pack: 'base');
    final few = [said(1, 'jordan'), said(2, 'jordan'), for (var i = 3; i < 9; i++) said(i, 'gulf')];
    final bank = QuestionBank({for (final kind in ContentKind.values) kind: kind == ContentKind.proverbs ? few : wholeBank.of(kind)});
    final ends = RoomContent(bank: bank, cases: cases, rnd: Random(1)).otherEnds(few.first, 3);
    expect((ends.first, ends.toSet().length), ('آخر 2', 3));
  });

  group('مين فينا', () {
    test('the majority voters win', () {
      expect(RoomEngine.whoGains({'a': 'x', 'b': 'x', 'c': 'y'}), {'a': 100, 'b': 100});
      expect(RoomEngine.whoGains({'a': 'x', 'b': 'y'}), isEmpty);
      expect(RoomEngine.whoGains({'a': 'x', 'b': 'x', 'c': 'y', 'd': 'y'}).length, 4);
    });

    test('votes go through the engine', () {
      final e = room()..start([OnlineRound.who]);
      e.next(0);
      expect(e.state.prompt!.kind, 'vote');
      for (final (who, pick) in [('h', 'p1'), ('p1', 'p1'), ('p2', 'h')]) {
        e.receive(who, {'type': 'answer', 'step': e.state.stepKey, 'value': pick}, 10);
      }
      expect(e.state.gains, {'h': 100, 'p1': 100});
    });
  });

  test('مثّلها: only the actor calls it; both get points', () {
    final e = room()..start([OnlineRound.act]);
    expect(e.state.steps, 3);
    e.next(0);
    expect(e.state.phase, RoomPhase.act);
    final actor = e.state.prompt!.actor!;
    final other = e.state.players.firstWhere((p) => p.id != actor).id;
    final word = e.state.prompt!.word;
    e.receive(other, {'type': 'act', 'step': e.state.stepKey, 'value': word, 'got': other}, 10);
    expect(e.state.prompt!.guessed, isEmpty);
    e.receive(actor, {'type': 'act', 'step': e.state.stepKey, 'value': word, 'got': other}, 10);
    expect(e.state.prompt!.guessed.single, startsWith(word));
    expect(e.state.prompt!.word, isNot(word));
    // A second tap on the same word counts for nothing.
    e.receive(actor, {'type': 'act', 'step': e.state.stepKey, 'value': word, 'got': other}, 11);
    expect(e.state.prompt!.guessed.length, 1);
    e.receive(actor, {'type': 'act', 'step': e.state.stepKey, 'value': e.state.prompt!.word, 'got': null}, 20);
    expect(e.state.prompt!.guessed.length, 1);
    e.tick(60000);
    expect(e.state.phase, RoomPhase.reveal);
    expect(e.state.gains, {other: 100, actor: 100});
    e.next(0);
    expect(e.state.prompt!.actor, isNot(actor));
  });

  test('قضية: who caught the culprit gets 200', () {
    final e = room()..start([OnlineRound.mystery]);
    e.next(0);
    final c = e.currentCase!;
    expect(e.state.prompt!.caseId, c.id);
    final innocent = c.suspects.firstWhere((s) => s.id != c.culprit).id;
    for (final (who, pick) in [('h', c.culprit), ('p1', innocent), ('p2', c.culprit)]) {
      e.receive(who, {'type': 'answer', 'step': e.state.stepKey, 'value': pick}, 10);
    }
    expect(e.state.gains, {'h': 200, 'p2': 200});
  });

  test('the state survives JSON, as it will in Firestore', () {
    final e = room()..start([OnlineRound.trivia, OnlineRound.who]);
    e.next(0);
    final back = RoomState.fromJson(wire(e.state, left: 14200));
    expect(back.left, 14200);
    expect(back.toJson(), e.state.toJson());
  });

  test('a whole game through the memory backend, with bots', () async {
    final backend = MemoryRoomBackend(rnd: Random(3));
    var clock = 0;
    final h = await RoomHost.open(backend, host, content(), clock: () => clock, tick: const Duration(milliseconds: 5));
    final bots = [for (var i = 0; i < 3; i++) RoomBot(RoomClient(backend, h.code, 'b$i'), cases, rnd: Random(i), speed: 0)..run()];
    for (final (i, b) in bots.indexed) {
      await b.client.join('بوت $i', '🤖');
    }
    final me = h.seat;
    final seen = <RoomPhase>{};
    final sub = me.states.listen((s) => seen.add(s!.phase));
    await pumpEventQueue();
    expect(h.engine.state.players.length, 4);
    await h.start([OnlineRound.trivia, OnlineRound.who, OnlineRound.mystery]);
    while (h.engine.state.phase != RoomPhase.finished) {
      if (h.engine.state.phase == RoomPhase.question) {
        // The host answers too, then waits for the bots.
        final s = h.engine.state;
        await me.answer(s.stepKey, s.prompt!.kind == 'vote' ? 'b0' : (s.prompt!.kind == 'choice' ? 0 : h.engine.currentCase!.culprit));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        clock += 200000;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await h.next();
      await pumpEventQueue();
    }
    expect(seen, containsAll([RoomPhase.lobby, RoomPhase.intro, RoomPhase.question, RoomPhase.reveal, RoomPhase.scores]));
    expect(h.engine.state.players.fold(0, (a, p) => a + p.score), greaterThan(0));
    await sub.cancel();
    for (final b in bots) {
      b.stop();
    }
    await h.close();
    expect(await backend.peek(h.code), isNull);
  });
  testWidgets('the host screen: lobby, a friend joins, a question, the reveal', (tester) async {
    final backend = MemoryRoomBackend(rnd: Random(4));
    late RoomHost h;
    h = await RoomHost.open(backend, host, content());
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RoomScreen(client: h.seat, host: h, cases: cases),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<CodeTiles>(find.byType(CodeTiles)).code, h.code);
    expect(find.text('ننتظر أصحابك يدخلون…'), findsOneWidget);
    final friend = RoomClient(backend, h.code, 'p1');
    await friend.join('علي', '😎');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('علي'), findsOneWidget);
    await tester.tap(find.text('يلا نبدأ!'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('الجولة 1 / 5'), findsOneWidget);
    await tester.tap(find.text('يلا!'));
    await tester.pump(const Duration(seconds: 1));
    final s = h.engine.state;
    expect(s.phase, RoomPhase.question);
    await tester.tap(find.byKey(ValueKey('option-${s.prompt!.answer}')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('ننتظر الباقين'), findsOneWidget);
    await friend.answer(s.stepKey, (s.prompt!.answer + 1) % 4);
    await tester.pump(const Duration(seconds: 1));
    expect(h.engine.state.phase, RoomPhase.reveal);
    expect(find.text('التالي'), findsOneWidget);
    expect(h.engine.state.player('h')!.score, greaterThan(100));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(await backend.peek(h.code), isNull);
  });
}
