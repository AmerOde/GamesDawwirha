import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/cases/case_screen.dart';

List<CaseFile> cases() {
  final raw = jsonDecode(File('assets/content/cases_base.json').readAsStringSync()) as Map<String, dynamic>;
  return [for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) CaseFile.fromJson(j)];
}

void main() {
  group('content', () {
    final all = cases();

    test('every case is complete', () {
      expect(all.length, greaterThanOrEqualTo(10));
      expect(all.map((c) => c.id).toSet().length, all.length);
      for (final c in all) {
        expect(c.evidence.length, 3, reason: c.id);
        expect(c.suspects.length, 4, reason: c.id);
        expect(c.suspects.map((s) => s.id).toSet().length, 4, reason: c.id);
        expect(c.suspects.map((s) => s.name).toSet().length, 4, reason: c.id);
        expect(c.suspects.where((s) => s.id == c.culprit).length, 1, reason: c.id);
        for (final t in [c.title, c.intro, c.hint, c.solution, ...c.evidence.map((e) => e.text), ...c.suspects.map((s) => s.statement)]) {
          expect(t.trim(), isNotEmpty, reason: c.id);
        }
      }
    });

    test('the hint never names the culprit, the solution always does', () {
      for (final c in all) {
        expect(c.hint.contains(c.culpritSuspect.name), isFalse, reason: c.id);
        expect(c.solution.contains(c.culpritSuspect.name), isTrue, reason: c.id);
      }
    });

    test('the culprit is not always in the same spot on screen', () {
      final spots = {for (final c in all) c.lineup.indexWhere((s) => s.id == c.culprit)};
      expect(spots.length, greaterThan(1));
      // The lineup is stable for a case.
      expect(all.first.lineup.map((s) => s.id), all.first.lineup.map((s) => s.id));
    });
  });

  group('attempt', () {
    final c = cases().first;
    final innocent = c.suspects.where((s) => s.id != c.culprit).map((s) => s.id).toList();

    test('a clean solve is 3 stars', () {
      final a = CaseAttempt(c);
      expect(a.accuse(c.culprit), isTrue);
      expect(a.outcome, CaseOutcome.solved);
      expect(a.stars, 3);
    });

    test('the hint and a wrong accusation each cost a star, never below one', () {
      final a = CaseAttempt(c)..hint();
      expect(a.accuse(innocent[0]), isFalse);
      expect(a.done, isFalse);
      expect(a.accuse(c.culprit), isTrue);
      expect(a.stars, 1);
    });

    test('accusing the same innocent twice does not count', () {
      final a = CaseAttempt(c)..accuse(innocent[0]);
      a.accuse(innocent[0]);
      expect(a.wrong.length, 1);
      expect(a.done, isFalse);
    });

    test('two wrong accusations and the culprit gets away', () {
      final a = CaseAttempt(c)
        ..accuse(innocent[0])
        ..accuse(innocent[1]);
      expect(a.outcome, CaseOutcome.failed);
      expect(a.stars, 0);
      expect(a.accuse(c.culprit), isFalse);
    });

    test('group: who picked the culprit', () {
      expect(rightDetectives(c, [innocent[0], c.culprit, c.culprit, innocent[1]]), [1, 2]);
    });
  });

  group('progress', () {
    final all = cases();

    test('two cases open at the start, each finished one opens another', () {
      var p = const CaseProgress();
      expect([for (var i = 0; i < all.length; i++) p.isOpen(all, i)].where((o) => o).length, 2);
      p = p.record(all[0].id, 0);
      expect(p.isOpen(all, 2), isTrue);
      expect(p.isOpen(all, 3), isFalse);
    });

    test('keeps the best stars', () {
      final p = const CaseProgress().record('c01', 3).record('c01', 1);
      expect(p.starsFor('c01'), 3);
      expect(p.total, 3);
    });

    test('the store remembers', () async {
      final s = CaseStore.memory();
      await s.record('c02', 2);
      expect(s.progress.starsFor('c02'), 2);
      expect(s.progress.isDone('c02'), isTrue);
    });
  });

  testWidgets('accusing the culprit solves the case', (tester) async {
    final all = cases();
    final store = CaseStore.memory();
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: CaseScreen(cases: all, index: 0, store: store),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('ألعبها لحالي 🕵️'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('📌 الأدلة'), findsOneWidget);
    await tester.tap(find.text('اتّهم 👉'));
    await tester.pump(const Duration(seconds: 1));
    final innocent = all[0].suspects.firstWhere((s) => s.id != all[0].culprit);
    await tester.tap(find.byKey(ValueKey('suspect-${innocent.id}')));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('بقت لك محاولة وحدة ☝️'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('suspect-${all[0].culprit}')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('🎉 كشفته!'), findsOneWidget);
    expect(store.progress.starsFor(all[0].id), 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('group mode: everyone accuses, then the reveal', (tester) async {
    final all = cases();
    final c = all[1];
    final store = CaseStore.memory();
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: CaseScreen(cases: all, index: 1, store: store),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('مع الجماعة 👥'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('اتّهموا سرّاً 🤫'));
    await tester.pump(const Duration(seconds: 1));
    // Two detectives.
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    await tester.tap(find.text('يلا نتّهم!'));
    await tester.pump(const Duration(seconds: 1));
    final wrong = c.suspects.firstWhere((s) => s.id != c.culprit);
    for (final pick in [c.culprit, wrong.id]) {
      await tester.tap(find.textContaining('جاهز'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(ValueKey('suspect-$pick')));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('المحققين الشاطرين 🕵️'), findsOneWidget);
    expect(find.text('✅'), findsOneWidget);
    expect(find.text('❌'), findsOneWidget);
    expect(store.progress.isDone(c.id), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
