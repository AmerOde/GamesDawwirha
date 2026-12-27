import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/features/rounds/act_turn_view.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/countdown_ring.dart';
import 'package:majlis/widgets/flip_card.dart';
import 'package:majlis/widgets/pause_scope.dart';

import 'fonts.dart';
import 'online_helpers.dart';

/// The app leaves the screen for [time]: no frames, but the time goes by.
Future<void> away(WidgetTester tester, Duration time) async {
  for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await tester.binding.delayed(time);
  for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await tester.pump();
}

/// A clock counts from the frame after it is started.
Future<void> start(WidgetTester tester, CountdownController c) async {
  c.start();
  await tester.pump();
}

/// [seconds] go by with frames, as in play.
Future<void> wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

final veil = find.text('وقّفنا الوقت');
final goOn = find.text('كمّلوا');

Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: PauseScope(child: Center(child: child)),
    ),
  ),
);

/// A real سهرة on the game screen, in the middle of [round].
class Party {
  Party(this.tester, RoundType round, {int players = 3}) {
    game.start(
      roster: [for (var i = 0; i < players; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
      settings: GameSettings(rounds: {round}, length: GameLength.short, bets: false),
      teams: const {},
      bank: bank,
    );
  }

  final WidgetTester tester;
  final box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(4)))]);
  GameController get game => box.read(gameProvider.notifier);
  GameState? get state => box.read(gameProvider);

  /// Opens the game screen over another page, as in the app.
  Future<void> open() async {
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: box,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Directionality(textDirection: TextDirection.rtl, child: GameScreen()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await wait(tester, 2);
  }

  Future<void> tap(Finder f) async {
    await tester.tap(f);
    await tester.pump();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    box.dispose();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  setUpAll(loadAppFonts);

  testWidgets('a call in the middle of a question: the clock waits for «كمّلوا»', (tester) async {
    final c = CountdownController();
    var up = 0;
    await show(tester, CountdownRing(controller: c, seconds: 15, onTimeUp: () => up++));
    await start(tester, c);
    await wait(tester, 4);
    final (left, used) = (c.secondsLeft, c.elapsedMs);
    expect(left, 11);

    await away(tester, const Duration(minutes: 3));
    expect(veil, findsOneWidget);
    await wait(tester, 5);
    expect((c.secondsLeft, c.elapsedMs, up), (left, used, 0), reason: 'the time still stands under the veil');

    await tester.tap(goOn);
    await tester.pump();
    expect(veil, findsNothing);
    await wait(tester, 10);
    expect((c.secondsLeft, up), (1, 0), reason: 'and goes on from there');
    await wait(tester, 2);
    expect(up, 1);
  });

  testWidgets('leaving twice before «كمّلوا» changes nothing', (tester) async {
    final c = CountdownController();
    await show(tester, CountdownRing(controller: c, seconds: 15, onTimeUp: () {}));
    await start(tester, c);
    await wait(tester, 4);
    await away(tester, const Duration(seconds: 20));
    await away(tester, const Duration(seconds: 20));
    expect(veil, findsOneWidget);
    await tester.tap(goOn);
    await tester.pump();
    await wait(tester, 2);
    expect(c.secondsLeft, 9);
  });

  testWidgets('no clock running: no veil, and a stopped clock stays stopped', (tester) async {
    final c = CountdownController();
    await show(tester, CountdownRing(controller: c, seconds: 15, onTimeUp: () {}));
    await away(tester, const Duration(seconds: 20));
    expect(veil, findsNothing);
    await start(tester, c);
    await wait(tester, 4);
    c.stop();
    await away(tester, const Duration(seconds: 20));
    expect(veil, findsNothing);
    await wait(tester, 4);
    expect(c.secondsLeft, 11);
  });

  testWidgets('3-2-1 waits too', (tester) async {
    var done = 0;
    await show(tester, CountdownSplash(caption: 'استعدّوا', onDone: () => done++));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('2'), findsOneWidget);
    await away(tester, const Duration(minutes: 1));
    expect((find.text('2').evaluate().length, done), (1, 0));
    await tester.tap(goOn);
    await wait(tester, 3);
    expect(done, 1);
  });

  testWidgets('a trivia turn: three minutes away cost neither time nor the point for a fast answer', (tester) async {
    final p = Party(tester, RoundType.trivia);
    p.game
      ..beginRound()
      ..beginTurn();
    await p.open();
    await p.tap(find.byType(FlipCard));
    await wait(tester, 3);
    await away(tester, const Duration(minutes: 3));
    expect(veil, findsOneWidget);
    await p.tap(goOn);
    final (q, who) = (p.state!.trivia!, p.state!.currentPlayer);
    await p.tap(find.text(q.answer).last);
    final stats = p.state!.stats[who.id]!;
    expect(stats.correct, 1);
    expect(stats.answerMillis, lessThan(4000));
    expect(stats.score, greaterThan(200), reason: 'nearly all the speed points');
    await wait(tester, 2);
    await p.close();
  });

  testWidgets('⚔️ the duel’s clock waits', (tester) async {
    final p = Party(tester, RoundType.proverb, players: 2);
    p.game
      ..beginRound()
      ..finishRound();
    // Straight to a duel, wherever the plan puts it.
    p.box.read(gameProvider.notifier).state = p.state!.copyWith(
      phase: GamePhase.duel,
      duel: (p.state!.roster[0], p.state!.roster[1]),
      trivia: bank.of(ContentKind.trivia).first,
    );
    await p.open();
    await p.tap(find.text('جاهزين ⚔️'));
    await wait(tester, 3);
    int left() => int.parse(
      tester.widgetList<Text>(find.byWidgetPredicate((w) => w is Text && w.style?.fontSize == 38 && int.tryParse(w.data ?? '') != null)).first.data!,
    );
    await wait(tester, 4);
    final before = left();
    await away(tester, const Duration(minutes: 1));
    expect(veil, findsOneWidget);
    expect(left(), before);
    await p.tap(goOn);
    await wait(tester, 3);
    expect(left(), before - 3);
    await p.close();
  });

  testWidgets('«تطلعون؟» over a question: the clock waits, and goes on after «لا، نكمّل»', (tester) async {
    final p = Party(tester, RoundType.trivia);
    p.game
      ..beginRound()
      ..beginTurn();
    await p.open();
    await p.tap(find.byType(FlipCard));
    await wait(tester, 3);
    final ring = tester.widget<CountdownRing>(find.byType(CountdownRing)).controller;
    final left = ring.secondsLeft;
    await tester.binding.handlePopRoute();
    await wait(tester, 6);
    expect(ring.secondsLeft, left);
    expect(veil, findsNothing, reason: 'the question itself is enough');
    await p.tap(find.text('لا، نكمّل'));
    await wait(tester, 2);
    expect(ring.secondsLeft, left - 2);

    // Leaving for real.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await p.tap(find.text('إيه، اطلع'));
    await wait(tester, 2);
    expect(p.state, isNull);
    expect(find.text('open'), findsOneWidget);
    await p.close();
  });

  testWidgets('a call while «تطلعون؟» is up: the veil stays until «كمّلوا»', (tester) async {
    final p = Party(tester, RoundType.trivia);
    p.game
      ..beginRound()
      ..beginTurn();
    await p.open();
    await p.tap(find.byType(FlipCard));
    await wait(tester, 3);
    final ring = tester.widget<CountdownRing>(find.byType(CountdownRing)).controller;
    final left = ring.secondsLeft;
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await away(tester, const Duration(seconds: 30));
    await p.tap(find.text('لا، نكمّل'));
    await wait(tester, 3);
    expect(veil, findsOneWidget);
    expect(ring.secondsLeft, left);
    await p.tap(goOn);
    await wait(tester, 2);
    expect(ring.secondsLeft, left - 2);
    await p.close();
  });

  test('🎭 after a pause the phone goes back to the forehead before a tilt counts', () {
    final t = TiltDetector();
    expect(t.feed(0), isNull);
    t.rest();
    expect(t.feed(-9), isNull, reason: 'picked up from the table');
    expect(t.feed(0), isNull);
    expect(t.feed(-9), TiltAction.correct);
  });
}
