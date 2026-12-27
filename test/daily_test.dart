import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/daily/daily_screen.dart';

import 'fonts.dart';

List<DailyPuzzle> puzzles() {
  final raw = jsonDecode(File('assets/content/daily_base.json').readAsStringSync()) as Map<String, dynamic>;
  return [for (final j in (raw['items'] as List).cast<Map<String, dynamic>>()) DailyPuzzle.fromJson(j)];
}

/// Strips what changes between spellings, to catch a clue that gives the
/// answer away.
String plain(String s) => s.replaceAll(RegExp('[ًٌٍَُِّْـ]'), '').replaceAll(RegExp('^(وال|بال|ال|لل)'), '').replaceAll('ة', 'ه');

/// A clue's words, plain, so «قعود» does not count as «عود».
Set<String> words(String clue) => {
  for (final w in clue.split(RegExp(r'[^\u0621-\u064A]+')))
    if (w.isNotEmpty) plain(w),
};

void main() {
  setUpAll(loadAppFonts);

  group('content', () {
    test('unique, five clues each, short answers', () {
      final all = puzzles();
      expect(all.length, greaterThanOrEqualTo(121));
      expect(all.map((p) => p.id).toSet(), hasLength(all.length));
      expect(all.map((p) => p.answer).toSet(), hasLength(all.length), reason: 'no answer twice');
      for (final p in all) {
        expect(p.clues, hasLength(5), reason: p.id);
        expect(p.clues.toSet(), hasLength(5), reason: p.id);
        expect(p.letters.length, inInclusiveRange(3, 10), reason: p.id);
        expect(p.categoryLabel, isNot(startsWith('❓')), reason: '${p.id} category');
        expect(p.fact, isNotEmpty, reason: p.id);
        for (final w in p.answer.split(' ')) {
          for (final c in p.clues) {
            expect(words(c), isNot(contains(plain(w))), reason: '${p.id}: «$c» gives away «$w»');
          }
        }
      }
    });
  });

  group('days', () {
    test('the days people already had keep their puzzles', () {
      // The order of the first version: 60 puzzles, shuffled with this seed.
      final first = [for (var i = 1; i <= 60; i++) 'd${'$i'.padLeft(3, '0')}'];
      final order = List.generate(60, (i) => i)..shuffle(Random(2027));
      expect([for (var day = 0; day < 60; day++) puzzleForDay(puzzles(), day).id], [for (final i in order) first[i]]);
    });

    test('new puzzles at the end change no day before them', () {
      final all = puzzles();
      final more = [
        ...all,
        DailyPuzzle.fromJson(const {
          'id': 'new',
          'category': 'food',
          'answer': 'خبز',
          'clues': ['1', '2', '3', '4', '5'],
        }),
      ];
      expect([for (var d = 0; d < all.length; d++) puzzleForDay(more, d).id], [for (final p in all) p.id]);
    });

    test('nothing repeats before April 2027, and the special days have theirs', () {
      final all = puzzles();
      String on(int month, int day) => puzzleForDay(all, dayNumber(DateTime(2027, month, day))).answer;
      expect(dayNumber(DateTime(2027, 3, 31)), lessThan(all.length));
      expect(on(1, 30), 'ضباب');
      expect(on(2, 8), 'إفطار', reason: 'the first day of Ramadan, as expected');
      expect(on(2, 22), 'الدرعية', reason: 'Saudi Founding Day');
      expect(on(2, 25), 'المباركية', reason: 'Kuwait’s National Day');
      expect(on(3, 9), 'عيد');
    });

    test('everyone gets the same puzzle on a day, and every puzzle has its day', () {
      final all = puzzles();
      final d = dayNumber(DateTime(2027, 2, 20, 23, 59));
      expect(d, dayNumber(DateTime(2027, 2, 20, 0, 1)), reason: 'turns over at local midnight');
      expect(dayNumber(DateTime(2026, 12, 1)), 0);
      expect(puzzleForDay(all, d).id, puzzleForDay(all, d).id);
      expect({for (var i = 0; i < all.length; i++) puzzleForDay(all, i).id}, hasLength(all.length));
    });

    test('tiles hold every letter of the answer, the same board all day', () {
      for (final p in puzzles()) {
        final t = tilesFor(p, 5);
        expect(t, tilesFor(p, 5));
        expect(t.length, greaterThanOrEqualTo(12));
        final pool = [...t];
        for (final l in p.letters) {
          expect(pool.remove(l), isTrue, reason: '${p.id} needs «$l»');
        }
      }
    });
  });

  group('playing', () {
    final p = puzzles().first;

    test('a wrong guess costs a clue; wrong on the last clue loses', () {
      final a = DailyAttempt(p);
      expect(a.guess(['x']), isFalse);
      expect(a.revealed, 2);
      a.hint();
      expect(a.revealed, 3);
      a
        ..guess(['x'])
        ..guess(['x']);
      expect(a.revealed, 5);
      expect(a.canHint, isFalse);
      expect(a.guess(['x']), isFalse);
      expect(a.outcome, DailyOutcome.lost);
      expect(a.squares, '🟥🟥🟥🟥🟥');
    });

    test('a win on clue 2 shows red then green', () {
      final a = DailyAttempt(p)..hint();
      expect(a.guess(p.letters), isTrue);
      expect(a.squares, '🟥🟩⬜⬜⬜');
      expect(shareText(a, 9, 3), contains('#10'));
      expect(shareText(a, 9, 3), isNot(contains(p.answer)), reason: 'no spoilers');
    });

    test('streaks grow on consecutive days and break on a miss or a loss', () {
      var s = const DailyStats();
      DailyStats win(DailyStats s, int day) => s.record(DailyAttempt(p)..guess(p.letters), day);
      s = win(s, 10);
      s = win(s, 11);
      expect(s.streakOn(11), 2);
      expect(s.streakOn(12), 2, reason: 'today not played yet');
      expect(s.streakOn(13), 0, reason: 'missed a day');
      s = win(s, 13);
      expect(s.streak, 1);
      expect(s.best, 2);
      final lost = DailyAttempt(p);
      for (var i = 0; i < 5; i++) {
        lost.guess(['x']);
      }
      s = s.record(lost, 14);
      expect(s.streak, 0);
      expect((s.played, s.won, s.dist.first), (4, 3, 3));
    });

    test('progress survives closing the app, and a result counts once', () {
      final a = DailyAttempt(p)..hint();
      var s = const DailyStats().record(a, 20);
      expect(s.played, 0);
      final back = s.attemptFor(p, 20);
      expect(back.revealed, 2);
      expect(s.attemptFor(p, 21).revealed, 1, reason: 'a new day, a new puzzle');
      back.guess(back.puzzle.letters);
      s = s.record(back, 20);
      s = s.record(back, 20);
      expect(s.played, 1);
    });
  });

  testWidgets('every puzzle fits a small phone, with room for its clues, and after it', (tester) async {
    addTearDown(tester.view.reset);
    final all = puzzles();
    for (final (day, p) in all.indexed) {
      // The smallest screen, and the smallest one سلّوم still talks on.
      for (final (size, outcome) in const [
        (Size(320, 568), DailyOutcome.playing),
        (Size(320, 568), DailyOutcome.won),
        (Size(320, 666), DailyOutcome.playing),
      ]) {
        tester.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        final store = DailyStore.memory();
        await store.save(DailyStats(day: day, revealed: 5, outcome: outcome));
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SafeArea(
                  child: DailyBoard(
                    key: ValueKey('$day $size $outcome'),
                    puzzles: all,
                    store: store,
                    now: dailyEpoch.add(Duration(days: day, hours: 12)),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '${p.id} «${p.answer}» $size $outcome');
        if (outcome == DailyOutcome.playing) {
          expect(tester.getSize(find.byType(ListView)).height, greaterThan(70), reason: '${p.id} «${p.answer}» $size: the clue must be readable');
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('spelling the answer from the tiles solves the puzzle', (tester) async {
    final all = puzzles();
    final now = DateTime(2027, 1, 5, 12);
    final store = DailyStore.memory();
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: DailyBoard(puzzles: all, store: store, now: now),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final day = dayNumber(now);
    final p = puzzleForDay(all, day);
    final tiles = tilesFor(p, day);
    final used = <int>{};
    for (final l in p.letters) {
      final i = [for (var k = 0; k < tiles.length; k++) k].firstWhere((k) => tiles[k] == l && !used.contains(k));
      used.add(i);
      await tester.tap(find.byKey(ValueKey('tile-$i')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('🎉 حلّيته!'), findsOneWidget);
    expect(store.stats.won, 1);
    expect(store.stats.dist.first, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
