import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/rounds/fingers/fingers_round_view.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/game_icon.dart';

/// Drives the ✋ arena with real multi-touch, which the emulator cannot do.
void main() {
  Future<({List<bool> finished, List<String> lines, List<int> clear})> pumpArena(WidgetTester tester, FingerGame game) async {
    final finished = <bool>[];
    final lines = <String>[];
    final clear = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FingerArena(game: game, random: Random(7), onSay: (line, _) => lines.add(line), onFinished: finished.add, onClear: () => clear.add(1)),
        ),
      ),
    );
    return (finished: finished, lines: lines, clear: clear);
  }

  Future<void> tidy(WidgetTester tester) async {
    // Disposing the arena cancels its timers and looping animations.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('⚡ lifting before green knocks you out; the first lift after green wins', (tester) async {
    final r = await pumpArena(tester, FingerGame.reaction);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(find.text('لا تشيلون!'), findsOneWidget);
    await a.up();
    await tester.pump();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget, reason: 'too early');
    expect(r.finished, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('شيلوا!!'), findsOneWidget);
    await b.up();
    await tester.pump();
    expect(r.finished, [true]);
    expect(r.clear, [1], reason: 'no finger left on the screen');
    expect(find.byWidgetPredicate((w) => w is GameIcon && w.asset == GameArt.bigCrown), findsOneWidget);
    await tidy(tester);
  });

  testWidgets('⚡ everyone lifts early: nobody wins', (tester) async {
    final r = await pumpArena(tester, FingerGame.reaction);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1700));
    await a.up();
    await b.up();
    await tester.pump();
    expect(r.finished, [false]);
    await tidy(tester);
  });

  testWidgets('💣 the last finger lifted before the bang wins', (tester) async {
    final r = await pumpArena(tester, FingerGame.bomb);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    final c = await tester.startGesture(const Offset(200, 500), pointer: 3);
    await tester.pump(const Duration(milliseconds: 1700));
    expect(find.text('💣'), findsOneWidget);
    await a.up();
    await tester.pump(const Duration(milliseconds: 1000));
    await b.up();
    await tester.pump(const Duration(seconds: 13));
    expect(r.finished, [true], reason: 'b lifted last before the bomb; c blew up');
    expect(find.text('💥'), findsOneWidget, reason: 'c was still down');
    expect(r.clear, isEmpty, reason: 'c is still touching');
    await c.up();
    await tester.pump();
    expect(r.clear, [1]);
    await tidy(tester);
  });

  testWidgets('🍀 luck always lands on a finger', (tester) async {
    final r = await pumpArena(tester, FingerGame.luck);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    final b = await tester.startGesture(const Offset(300, 400), pointer: 2);
    await tester.pump(const Duration(milliseconds: 1700));
    for (var i = 0; i < 60 && r.finished.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(r.finished, [true]);
    await a.up();
    await b.up();
    await tester.pump();
    await tidy(tester);
  });

  testWidgets('one finger alone never starts a challenge', (tester) async {
    final r = await pumpArena(tester, FingerGame.reaction);
    final a = await tester.startGesture(const Offset(100, 200), pointer: 1);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('نحتاج 2 على الأقل'), findsOneWidget);
    await a.up();
    await tester.pump();
    expect(r.finished, isEmpty);
    await tidy(tester);
  });
}
