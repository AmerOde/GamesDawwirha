import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';

import 'online_helpers.dart';

/// Ali's phone (p1) in a room where the test plays the host.
class Guest {
  Guest(this.tester);
  final WidgetTester tester;
  final rooms = TestRooms();
  late final String code;
  int _version = 0;

  /// Opens the room screen on [first].
  Future<void> open(RoomState first) async {
    code = await rooms.create(wire(first));
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RoomScreen(client: RoomClient(rooms, code, 'p1'), cases: cases, name: 'علي', emoji: '😎'),
          ),
        ),
      ),
    );
    await settle();
  }

  /// The host publishes [s].
  Future<void> show(RoomState s, {int? left}) async {
    await rooms.publish(code, wire(s, left: left)..['version'] = ++_version);
    await settle();
  }

  /// Lets views swap, on a clock that barely moves.
  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// A minute goes by in seconds, as frames do.
  Future<void> wait(int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  List<Object?> get said => [for (final m in rooms.sent) m.body['type']];

  /// What the countdown shows.
  int get clock {
    final ring = find.ancestor(of: find.byType(CircularProgressIndicator), matching: find.byType(Stack)).first;
    return int.parse(tester.widget<Text>(find.descendant(of: ring, matching: find.byType(Text))).data!);
  }

  Future<void> away(bool yes) async {
    final states = yes
        ? [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]
        : [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];
    for (final s in states) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await settle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  }
}

/// A trivia question with p1 in the room.
RoomEngine asking({int players = 3}) => room(players: players)
  ..start([OnlineRound.trivia])
  ..next(0);

void main() {
  testWidgets('knocks, says when nobody opens, and gets in', (tester) async {
    final g = Guest(tester);
    await g.open(room(players: 1).state);
    expect(find.textContaining('ندقّ الباب'), findsOneWidget);
    expect(g.rooms.sent.single.body, {'type': 'join', 'name': 'علي', 'emoji': '😎'});
    await g.wait(11);
    expect(find.textContaining('خلّ سارة يفتح اللعبة'), findsOneWidget);
    expect(g.said, ['join', 'join']);
    await g.wait(60);
    expect(g.said.length, 4, reason: 'it does not knock for ever');
    await g.show(room(players: 2).state);
    expect(find.textContaining('دخلت! 🎉'), findsOneWidget);
    await g.wait(15);
    expect(g.said.length, 4);
    await g.close();
  });

  testWidgets('a full room says so', (tester) async {
    final g = Guest(tester);
    final full = RoomEngine(code: '1', host: host, content: content());
    for (var i = 2; i <= 10; i++) {
      full.join('p$i', 'لاعب $i', '😎');
    }
    await g.open(full.state);
    expect(find.textContaining('الغرفة مليانة'), findsOneWidget);
    expect(g.said, isEmpty);
    await g.close();
  });

  testWidgets('too late for this game, in for the next', (tester) async {
    final g = Guest(tester);
    final e = RoomEngine(code: '1', host: host, content: content())..join('p2', 'لاعب', '😎');
    e.start([OnlineRound.trivia]);
    await g.open(e.state);
    expect(find.textContaining('بدأوا قبل توصل'), findsOneWidget);
    expect(g.said, isEmpty);
    while (e.state.phase != RoomPhase.finished) {
      e.next(0);
    }
    e.again();
    await g.show(e.state);
    expect(g.said, ['join']);
    await g.close();
  });

  testWidgets('back in a room it was in: tells the host', (tester) async {
    final g = Guest(tester);
    await g.open(asking().state);
    expect(g.said, ['join']);
    expect(find.byKey(const ValueKey('option-0')), findsOneWidget);
    await g.close();
  });

  testWidgets('another version, then one it can read', (tester) async {
    final g = Guest(tester);
    await g.open(room().state);
    await g.rooms.publish(g.code, wire(room().state)..['proto'] = 99);
    await g.settle();
    expect(find.textContaining('حدّث لعبتك'), findsOneWidget);
    await g.show(room().state);
    expect(find.textContaining('دخلت! 🎉'), findsOneWidget);
    await g.close();
  });

  testWidgets('the host closed the room', (tester) async {
    final g = Guest(tester);
    await g.open(room().state);
    await g.rooms.close(g.code);
    await g.settle();
    expect(find.textContaining('الغرفة تسكّرت'), findsOneWidget);
    await g.close();
  });

  testWidgets('no connection: said after a moment, not for a hiccup', (tester) async {
    final g = Guest(tester);
    await g.open(asking().state);
    g.rooms.online(false);
    await g.wait(1);
    g.rooms.online(true);
    await g.wait(3);
    expect(find.textContaining('النت مقطوع'), findsNothing);
    g.rooms.online(false);
    await g.wait(3);
    expect(find.textContaining('النت مقطوع'), findsOneWidget);
    g.rooms.online(true);
    await g.wait(1);
    expect(find.textContaining('النت مقطوع'), findsNothing);
    await g.close();
  });

  testWidgets('the host is away: a notice, and the clock stands still', (tester) async {
    final g = Guest(tester);
    final e = asking();
    await g.open(e.state);
    await g.wait(3);
    expect(g.clock, 12);
    e.pause(3400);
    await g.show(e.state, left: e.left(3400));
    expect(find.textContaining('الوقت واقف'), findsOneWidget);
    await g.wait(30);
    expect(g.clock, 12);
    e.resume(33400);
    await g.show(e.state, left: e.left(33400));
    expect(find.textContaining('الوقت واقف'), findsNothing);
    await g.wait(3);
    expect(g.clock, inInclusiveRange(8, 9));
    await g.close();
  });

  testWidgets('coming in mid-question it shows the host’s clock', (tester) async {
    final g = Guest(tester);
    final e = asking();
    await g.open(room().state);
    await g.show(e.state, left: 6000);
    expect(g.clock, 6);
    // Half a second of travel is no reason to jump.
    await g.wait(1);
    e.receive('p2', {'type': 'answer', 'step': e.state.stepKey, 'value': 0}, 0);
    await g.show(e.state, left: 5500);
    expect(g.clock, 5);
    // Six seconds off is.
    e.receive('h', {'type': 'answer', 'step': e.state.stepKey, 'value': 0}, 0);
    await g.show(e.state, left: 11000);
    expect(g.clock, 11);
    await g.close();
  });

  testWidgets('the host’s phone died: said once the time is long over', (tester) async {
    final g = Guest(tester);
    final e = asking();
    await g.open(e.state);
    await g.wait(16);
    expect(g.clock, 0);
    expect(find.textContaining('ما يرد'), findsNothing);
    await g.wait(9);
    expect(find.textContaining('جوال سارة ما يرد'), findsOneWidget);
    e.tick(1 << 40);
    await g.show(e.state);
    expect(find.textContaining('ما يرد'), findsNothing);
    await g.close();
  });

  testWidgets('an answer that didn’t get there can be given again', (tester) async {
    final g = Guest(tester);
    await g.open(asking().state);
    g.rooms.failing = true;
    await tester.tap(find.byKey(const ValueKey('option-1')));
    await g.settle();
    expect(find.textContaining('ما وصلت'), findsOneWidget);
    expect(find.textContaining('ننتظر الباقين'), findsNothing);
    g.rooms.failing = false;
    await tester.tap(find.byKey(const ValueKey('option-2')));
    await g.settle();
    expect(find.textContaining('ننتظر الباقين'), findsOneWidget);
    expect(g.rooms.sent.last.body['value'], 2);
    await tester.tap(find.byKey(const ValueKey('option-0'))); // too late to change
    await g.settle();
    expect(g.said, ['join', 'answer']);
    await g.close();
  });

  testWidgets('says "here" when a question went by without an answer, but not from the background', (tester) async {
    final g = Guest(tester);
    final e = asking();
    await g.open(e.state);
    e.tick(1 << 40);
    await g.show(e.state);
    expect(g.said, ['join', 'here']);
    e.next(0);
    await g.show(e.state);
    await tester.tap(find.byKey(const ValueKey('option-1')));
    await g.settle();
    e.receive('p1', g.rooms.sent.last.body, 0);
    e.tick(1 << 40);
    await g.show(e.state);
    expect(g.said, ['join', 'here', 'answer']);
    e.next(0);
    await g.show(e.state);
    await g.away(true);
    e.tick(1 << 40);
    await g.show(e.state);
    e.next(0);
    await g.show(e.state);
    e.tick(1 << 40);
    await g.show(e.state);
    expect(e.state.away, contains('p1'));
    expect(g.said, ['join', 'here', 'answer']);
    await g.away(false);
    expect(g.said, ['join', 'here', 'answer', 'here']);
    await g.close();
  });

  testWidgets('a case this app does not have', (tester) async {
    final g = Guest(tester);
    final e = room()
      ..start([OnlineRound.mystery])
      ..next(0);
    final j = wire(e.state);
    (j['prompt'] as Map)['caseId'] = 'from-the-future';
    await g.open(room().state);
    await g.show(RoomState.fromJson(j));
    expect(find.textContaining('هالقضية جديدة'), findsOneWidget);
    j['phase'] = 'reveal';
    await g.show(RoomState.fromJson(j));
    expect(find.textContaining('هالقضية ما عندك'), findsOneWidget);
    await g.close();
  });

  testWidgets('the actor’s second tap on a word sends nothing', (tester) async {
    final g = Guest(tester);
    final e = room()..start([OnlineRound.act]);
    e.next(0);
    while (e.state.prompt!.actor != 'p1') {
      e
        ..next(0)
        ..next(0);
    }
    await g.open(e.state);
    await tester.tap(find.byKey(const ValueKey('got-h')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('got-p2')), warnIfMissed: false);
    await tester.tap(find.text('صعبة! كلمة ثانية'), warnIfMissed: false);
    await g.settle();
    expect(g.said, ['join', 'act']);
    e.receive('p1', g.rooms.sent.last.body, 0);
    expect(e.state.prompt!.guessed.length, 1);
    await g.show(e.state);
    await tester.tap(find.byKey(const ValueKey('got-p2')));
    await g.settle();
    expect(g.said, ['join', 'act', 'act']);
    await g.close();
  });

  testWidgets('leaving mid-game asks, then tells the host', (tester) async {
    final g = Guest(tester);
    await g.open(asking().state);
    await tester.tap(find.byTooltip('رجوع'));
    await g.settle();
    expect(find.text('تطلع من الغرفة؟'), findsOneWidget);
    await tester.tap(find.text('لا'));
    await g.settle();
    expect(g.said, ['join']);
    await tester.tap(find.byTooltip('رجوع'));
    await g.settle();
    await tester.tap(find.text('إي'));
    await g.settle();
    expect(g.said, ['join', 'leave']);
    await g.close();
  });

  testWidgets('the host: one tap, one step; then another game', (tester) async {
    final rooms = TestRooms();
    final h = await RoomHost.open(rooms, host, content());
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
    await tester.pump(const Duration(milliseconds: 400));
    await RoomClient(rooms, h.code, 'p1').join('علي', '😎');
    await tester.pump(const Duration(seconds: 1));
    await h.start([OnlineRound.trivia]);
    await tester.pump(const Duration(seconds: 1));
    final go = tester.getCenter(find.text('يلا!'));
    // Two quick taps while the views swap.
    await tester.tapAt(go);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(go);
    await tester.pump(const Duration(milliseconds: 60));
    expect(h.engine.state.phase, RoomPhase.question);
    while (h.engine.state.phase != RoomPhase.finished) {
      await h.next();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('لعبة ثانية'));
    await tester.pump(const Duration(seconds: 1));
    expect(h.engine.state.phase, RoomPhase.lobby);
    expect(find.text('يلا نبدأ!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(await rooms.peek(h.code), isNull);
  });

  testWidgets('whatever state gets past the check can be shown', (tester) async {
    final g = Guest(tester);
    await g.open(room().state);
    var shown = 0;
    Future<void> spoil(Map<String, dynamic> Function() fresh, Map<String, dynamic>? Function(Map<String, dynamic> root) at) async {
      for (final k in at(fresh())!.keys.toList()) {
        for (final v in [null, 'x', -7, 99, 3.5, <Object>[], <String, Object>{}]) {
          final j = fresh();
          at(j)![k] = v;
          try {
            RoomState.fromJson(j);
          } on RoomUnreadable {
            continue;
          }
          await g.rooms.publish(g.code, j);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.takeException(), isNull, reason: '${j['phase']}: $k = $v');
          shown++;
        }
      }
    }

    for (final r in OnlineRound.values) {
      final e = room()
        ..start([r])
        ..next(0);
      if (r == OnlineRound.act) {
        final a = e.state.prompt!.actor!;
        e.receive(a, {'type': 'act', 'step': e.state.stepKey, 'value': e.state.prompt!.word, 'got': a == 'h' ? 'p1' : 'h'}, 0);
      } else {
        final Object v = r.kind == 'choice' ? 1 : (r.kind == 'vote' ? 'h' : e.currentCase!.culprit);
        e.receive('p2', {'type': 'answer', 'step': e.state.stepKey, 'value': v}, 0);
      }
      final asked = e.state;
      e.next(0);
      for (final s in [asked, e.state]) {
        await spoil(() => wire(s), (j) => j);
        await spoil(() => wire(s), (j) => j['prompt'] as Map<String, dynamic>?);
      }
    }
    expect(shown, greaterThan(200));
    await g.close();
  });
}
