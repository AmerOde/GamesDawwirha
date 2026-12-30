import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/features/rounds/duel/duel_intro.dart';
import 'package:majlis/features/rounds/duel/duel_lines.dart';
import 'package:majlis/features/rounds/duel/duel_result.dart';
import 'package:majlis/features/rounds/duel/split_field.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/countdown_ring.dart';

import 'fonts.dart';
import 'party_helpers.dart';

/// A سهرة that has come to ⚔️ الثأر. The first of the two sits across, on the
/// upper half of the phone.
class _Duel extends Party {
  _Duel(WidgetTester tester, {int first = 300, int second = 250}) : super(tester, RoundType.proverb, players: 2) {
    game
      ..beginRound()
      ..finishRound();
    final (a, b) = (state!.roster[0], state!.roster[1]);
    box.read(gameProvider.notifier).state = state!.copyWith(
      phase: GamePhase.duel,
      duel: (a, b),
      trivia: wholeBank.of(ContentKind.trivia).first,
      stats: {
        a.id: PlayerStats(score: first),
        b.id: PlayerStats(score: second),
      },
    );
  }

  TriviaItem get question => state!.trivia!;
  (int, int) get points => (state!.scoreOf(state!.roster[0]), state!.scoreOf(state!.roster[1]));

  /// Up to the question.
  Future<void> fight() async {
    await tap(find.text('جاهزين'));
    await wait(tester, 4);
  }

  Future<void> answer({required bool first, required bool right}) async {
    final both = find.text(right ? question.answer : question.wrong.first);
    expect(both, findsNWidgets(2));
    await tap(first ? both.first : both.last);
  }
}

void main() {
  setUpAll(loadAppFonts);

  const phones = [Size(360, 730), Size(450, 800), Size(800, 1200), Size(1280, 720)];
  SplitPose board(Size size) => DuelIntro.board(size, const EdgeInsets.only(top: 28), first: Colors.orange, second: Colors.teal);
  Iterable<Offset> points(Size size, [int n = 200]) {
    final r = Random(5);
    return [for (var i = 0; i < n; i++) Offset(r.nextDouble() * size.width, r.nextDouble() * size.height)];
  }

  test('the lightning is as fair as the rules: it looks the same from both sides, and no place is left out', () {
    for (final size in phones) {
      for (final pose in [
        board(size),
        SplitPose(middle: size.center(Offset.zero), angle: 0, floor: size.height + 60, first: Colors.red, second: Colors.blue),
      ]) {
        final first = pose.half(size, first: true), second = pose.half(size, first: false);
        for (final p in points(size)) {
          expect(first.contains(p), isNot(second.contains(p)));
          expect(first.contains(p), second.contains(pose.middle * 2 - p));
        }
      }
    }
  });

  test('the halves come in from outside of the screen, and the lightning strikes where they meet', () {
    for (final size in phones) {
      final pose = board(size), start = SplitField.opened(pose, 0);
      for (final first in [true, false]) {
        final half = start.half(size, first: first);
        // On a small phone or a big one: nothing of them at the edge before they come.
        expect(points(size).where((p) => p.dy < pose.floor && half.contains(p)), isEmpty, reason: '$size');
      }
      var last = start;
      for (var t = 0.0; t < SplitField.struck; t += 10) {
        final now = SplitField.opened(pose, t);
        expect(now.apart, lessThanOrEqualTo(last.apart));
        if (now.bolt > 0) expect(t, greaterThan(SplitField.meets - 20), reason: 'no lightning while they are apart');
        last = now;
      }
      expect(SplitField.opened(pose, SplitField.meets).apart, 0);
      expect(SplitField.opened(pose, SplitField.struck), pose);
    }
  });

  testWidgets('the first right answer takes the points, and the result says what it really cost', (tester) async {
    for (final (had, lost) in [(250, '-100'), (60, '-60'), (0, 'صفر أصلاً')]) {
      final d = _Duel(tester, second: had);
      await d.open();
      await d.fight();
      await d.answer(first: true, right: true);
      expect(d.points, (300 + PartyNumbers.duelPoints, max(0, had - PartyNumbers.duelPoints)));
      await wait(tester, 5);
      expect(find.text('+${PartyNumbers.duelPoints}'), findsOneWidget);
      expect(find.text(lost), findsOneWidget);
      if (had == 0) {
        final said = tester.widget<DuelResult>(find.byType(DuelResult)).line;
        expect(DuelLines.win.map((l) => l.replaceAll('{name}', 'لاعب 1')), contains(said));
        expect(DuelLines.win.join(), isNot(contains('النقاط')), reason: 'there were none to take');
      }
      expect(find.text('الجواب: ${d.question.answer}'), findsOneWidget);
      await d.tap(find.text('الجولة الجاية'));
      expect(d.state!.phase, isNot(GamePhase.duel));
      await d.close();
    }
  });

  testWidgets('a wrong answer locks that half and nothing else: the other one can take their time', (tester) async {
    final d = _Duel(tester);
    await d.open();
    await d.fight();
    await d.answer(first: true, right: false);
    await wait(tester, 1);
    // The rules of the board have such a sign too, but they are gone by now.
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    await d.answer(first: true, right: true);
    await wait(tester, 3);
    expect(d.points, (300, 250), reason: 'too late');
    expect(find.byType(DuelResult), findsNothing);
    await d.answer(first: false, right: true);
    await wait(tester, 4);
    expect(d.points, (200, 350));
    expect(find.text('لاعب 2'), findsOneWidget);
    await d.close();
  });

  testWidgets('nobody gets anything when both are wrong, or when the time is up', (tester) async {
    for (final both in [true, false]) {
      final d = _Duel(tester);
      await d.open();
      await d.fight();
      if (both) {
        await d.answer(first: false, right: false);
        await d.answer(first: true, right: false);
      } else {
        await wait(tester, PartyNumbers.duelSeconds);
      }
      await wait(tester, 4);
      expect(find.text('تعادل!'), findsOneWidget);
      expect(find.text('الجواب: ${d.question.answer}'), findsOneWidget);
      expect(d.points, (300, 250));
      await d.close();
    }
  });

  testWidgets('both have all of it on their own side, and nobody sees the question before the count is over', (tester) async {
    final d = _Duel(tester);
    await d.open();
    await d.tap(find.text('جاهزين'));
    await wait(tester, 1);
    Finder across(Finder what) => find.descendant(of: find.byWidgetPredicate((w) => w is RotatedBox && w.quarterTurns == 2), matching: what);
    expect(find.text('استعدّوا'), findsNWidgets(2));
    expect(find.text(d.question.text), findsNothing);
    await wait(tester, 3);
    for (final what in [
      find.text(d.question.text),
      find.byType(ClockFace),
      for (final t in [d.question.answer, ...d.question.wrong]) find.text(t),
    ]) {
      expect(what, findsNWidgets(2));
      expect(across(what), findsOneWidget, reason: 'upside down for the one who sits across');
    }
    // The answers are where the other one has them: as seen by each.
    final middle = tester.getRect(find.byType(SplitField)).center;
    for (final t in [d.question.answer, ...d.question.wrong]) {
      final upper = tester.getCenter(find.text(t).first), lower = tester.getCenter(find.text(t).last);
      expect((middle * 2 - upper - lower).distance, lessThan(1));
    }
    await d.close();
  });

  testWidgets('the lightning is drawn with one brush: Android 9 cannot bear pictures of two that follow each other', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: SplitField(pose: board(phones.first), opening: const AlwaysStoppedAnimation(1000), stands: const SizedBox()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final brushes = <Shader>[];
    expect(
      tester.renderObject(find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_BoltPainter')),
      paints..everything((_, arguments) {
        brushes.addAll([
          for (final a in arguments)
            if (a is Paint && a.shader is ImageShader) a.shader!,
        ]);
        return true;
      }),
    );
    expect(brushes, hasLength(3), reason: 'the light around it, the lightning, and how it glows');
    expect(brushes.toSet(), hasLength(1));
  });

  testWidgets('you feel the lightning and the «VS» once each, and nothing when you want no animations', (tester) async {
    for (final still in [false, true]) {
      if (still) noAnimations(tester);
      final d = _Duel(tester), felt = feel(tester);
      await d.open();
      expect([for (final (_, how) in felt) how], still ? isEmpty : ['heavyImpact', 'mediumImpact']);
      expect(find.text('جاهزين').hitTestable(), findsOneWidget);
      expect(find.text('الثأر!').hitTestable(), findsOneWidget);
      await wait(tester, 3);
      expect(felt.length, still ? 0 : 2);
      await d.close();
    }
  });

  testWidgets('whoever is ready before the board is open gets no late bangs in the count', (tester) async {
    final d = _Duel(tester), felt = feel(tester);
    await d.begin();
    await tester.pump(const Duration(milliseconds: 300));
    await d.tap(find.text('جاهزين'));
    final before = felt.length;
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('استعدّوا'), findsNWidgets(2));
    expect([for (final (_, how) in felt.skip(before)) how].where((h) => h == 'heavyImpact'), isEmpty);
    await d.close();
  });
}
