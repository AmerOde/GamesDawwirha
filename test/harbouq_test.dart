import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/harbouq/daily/harbouq_daily.dart';
import 'package:majlis/harbouq/engine/achievements.dart';
import 'package:majlis/harbouq/friends/challenge_code.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/engine/scoring.dart';
import 'package:majlis/harbouq/games/connect.dart';
import 'package:majlis/harbouq/games/eagle_eye.dart';
import 'package:majlis/harbouq/games/genius.dart';
import 'package:majlis/harbouq/games/liar.dart';
import 'package:majlis/harbouq/games/memory.dart';
import 'package:majlis/harbouq/games/missing.dart';
import 'package:majlis/harbouq/games/trick.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/host/harbouq_lines.dart';

import 'content_helpers.dart';

ChallengeOutcome right({int ms = 10000, int hints = 0}) => ChallengeOutcome(correct: true, ms: ms, limitMs: 60000, hints: hints);
const wrong = ChallengeOutcome(correct: false, ms: 60000, limitMs: 60000);

List<HarbouqLevel> levelsOf(String game) => [for (final j in contentFile('harbouq/$game.json').json.objects('levels')) HarbouqLevel.fromJson(j)];

void main() {
  test('the levels keep their names: saves and challenge codes go by them', () {
    for (final (game, levels) in [('liar', 3), ('trick', 3), ('memory', 3), ('missing', 3), ('connect', 3), ('eagle_eye', 3), ('genius', 2)]) {
      expect([for (final l in levelsOf(game)) l.id], containsAll([for (var i = 1; i <= levels; i++) 'lv$i']), reason: game);
    }
  });

  group('scoring', () {
    test('a fast right answer earns the speed bonus, a wrong one nothing', () {
      expect(const ChallengeOutcome(correct: true, ms: 0, limitMs: 60000).score, 150);
      expect(const ChallengeOutcome(correct: true, ms: 60000, limitMs: 60000).score, 100);
      expect(wrong.score, 0);
    });

    test('hints cost points but never drop a right answer below 40', () {
      expect(right(ms: 60000, hints: 1).score, 75);
      expect(right(ms: 60000, hints: 5).score, 40);
    });

    test('stars: none under half right, three for a fast clean run', () {
      expect(LevelResult([right(), wrong, wrong, wrong]).stars, 0);
      expect(LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]).stars, 3);
      expect(LevelResult([right(ms: 59000), right(ms: 59000), wrong, wrong]).stars, 1);
      expect(LevelResult([right(ms: 1000), right(ms: 1000), right(ms: 1000), wrong]).stars, 2);
    });
  });

  group('progress', () {
    test('player level thresholds', () {
      expect(const HarbouqProgress(xp: 0).playerLevel, 1);
      expect(const HarbouqProgress(xp: 99).playerLevel, 1);
      expect(const HarbouqProgress(xp: 100).playerLevel, 2);
      expect(const HarbouqProgress(xp: 300).playerLevel, 3);
      expect(const HarbouqProgress(xp: 150).xpIntoLevel, 50);
      expect(const HarbouqProgress(xp: 150).xpForNextLevel, 200);
    });

    test('the next level opens only after a star', () {
      var p = const HarbouqProgress();
      expect(p.isOpen(HarbouqGame.liar, 'lv1', before: null), isTrue);
      expect(p.isOpen(HarbouqGame.liar, 'lv2', before: 'lv1'), isFalse);
      (p, _) = p.finish(HarbouqGame.liar, 'lv1', LevelResult([right(), wrong, wrong, wrong]));
      expect(p.isOpen(HarbouqGame.liar, 'lv2', before: 'lv1'), isFalse);
      (p, _) = p.finish(HarbouqGame.liar, 'lv1', LevelResult([right(), right(), wrong, wrong]));
      expect(p.isOpen(HarbouqGame.liar, 'lv2', before: 'lv1'), isTrue);
    });

    test('a level once passed stays open, whatever is put before it', () {
      final (p, _) = const HarbouqProgress().finish(HarbouqGame.liar, 'lv2', LevelResult([right(), right()]));
      expect(p.isOpen(HarbouqGame.liar, 'lv2', before: 'a_new_one'), isTrue);
      expect(p.isOpen(HarbouqGame.liar, 'a_new_one', before: 'lv1'), isFalse);
    });

    test('replaying a cleared level pays little: no farming', () {
      final perfect = LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]);
      var p = const HarbouqProgress();
      final LevelReward first;
      (p, first) = p.finish(HarbouqGame.liar, 'lv1', perfect);
      expect(first.firstClear, isTrue);
      expect(first.baseXp, 8 + 45 + 25);
      final LevelReward again;
      (p, again) = p.finish(HarbouqGame.liar, 'lv1', perfect);
      expect(again.baseXp, 8);
      expect(again.newStars, 0);
      expect(p.record(HarbouqGame.liar, 'lv1').plays, 2);
      expect(p.totalStars, 3);
    });

    test('best stars and score are kept, never lowered', () {
      var p = const HarbouqProgress();
      (p, _) = p.finish(HarbouqGame.liar, 'lv1', LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]));
      (p, _) = p.finish(HarbouqGame.liar, 'lv1', LevelResult([right(), right(), wrong, wrong]));
      expect(p.record(HarbouqGame.liar, 'lv1').stars, 3);
      expect(p.record(HarbouqGame.liar, 'lv1').best, greaterThan(500));
    });

    test('progress survives a save and reload', () async {
      var p = const HarbouqProgress();
      (p, _) = p.finish(HarbouqGame.liar, 'lv2', LevelResult([right(), right()]));
      final back = HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.xp, p.xp);
      expect(back.record(HarbouqGame.liar, 'lv2').stars, 3);
      expect((back.lastGame, back.lastLevel), ('liar', 'lv2'));
    });
  });

  group('مين الكذّاب content', () {
    final levels = levelsOf('liar');

    test('every puzzle parses, names a liar among its suspects, and explains itself', () {
      expect(levels, hasLength(greaterThanOrEqualTo(3)));
      final ids = <String>{};
      for (final l in levels) {
        expect(l.items, isNotEmpty);
        expect(l.seconds, greaterThan(0));
        for (final j in l.items) {
          final p = LiarPuzzle.fromJson(j);
          expect(ids.add(p.id), isTrue, reason: 'duplicate id ${p.id}');
          expect(p.statements.length, inInclusiveRange(3, 4), reason: p.id);
          expect(p.statements.map((s) => s.who), contains(p.liar), reason: p.id);
          expect(p.statements.map((s) => s.who).toSet().length, p.statements.length, reason: '${p.id}: a suspect twice');
          expect(p.explanation, isNotEmpty);
          expect(p.hints, isNotEmpty, reason: p.id);
        }
      }
    });

    test('the liar does not keep the same seat: statements are shuffled each play', () {
      final p = LiarPuzzle.fromJson(levels.first.items.first);
      final seats = {for (var seed = 0; seed < 40; seed++) p.shuffled(Random(seed)).indexWhere((s) => s.who == p.liar)};
      expect(seats, hasLength(p.statements.length));
    });
  });

  test('a solved case pays XP once per new star, never twice for the same stars', () {
    const p = HarbouqProgress();
    final (a, first) = p.solveCase(oldStars: 0, stars: 2);
    expect(first.baseXp, 2 + 30 + 25);
    expect(first.firstClear, isTrue);
    final (b, again) = a.solveCase(oldStars: 2, stars: 2);
    expect(again.baseXp, 2, reason: 'replaying a solved case pays almost nothing');
    final (_, better) = b.solveCase(oldStars: 2, stars: 3);
    expect(better.baseXp, 2 + 15);
    expect(p.solveCase(oldStars: 0, stars: 0).$2.xp, 0, reason: 'a failed case pays nothing');
  });

  group('achievements and titles', () {
    test('titles climb with the level and never skip back', () {
      expect(titleFor(1), 'مبتدئ');
      expect(titleFor(4), 'فضولي');
      expect(titleFor(18), 'حربوق الصغير');
      expect(titleFor(40), 'حربوق الصغير');
      expect(nextTitle(1)?.level, 3);
      expect(nextTitle(18), isNull);
    });

    test('ids are unique and every goal is reachable', () {
      expect(achievements.map((a) => a.id).toSet(), hasLength(achievements.length));
      for (final a in achievements) {
        expect(a.goal, greaterThan(0), reason: a.id);
      }
    });

    test('a first clean, perfect level unlocks its achievements once, with their XP', () {
      final (p, r) = const HarbouqProgress().finish(HarbouqGame.liar, 'lv1', LevelResult([right(), right(), right(), right()]));
      final ids = r.achievements.map((a) => a.id);
      expect(ids, containsAll(['first_clear', 'perfect_1', 'no_hints']));
      expect(r.xp, r.baseXp + r.achievements.fold(0, (s, a) => s + a.xp));
      expect(p.earned, containsAll(ids));
      final (_, again) = p.finish(HarbouqGame.liar, 'lv1', LevelResult([right(), right(), right(), right()]));
      expect(again.achievements, isEmpty, reason: 'never unlocked twice');
    });

    test('the run of right answers carries across levels and breaks on a wrong one', () {
      var p = const HarbouqProgress();
      (p, _) = p.finish(HarbouqGame.trick, 'lv1', LevelResult([right(), right(), right()]));
      (p, _) = p.finish(HarbouqGame.trick, 'lv2', LevelResult([right(), right(), wrong, right()]));
      expect(p.stat(Stat.bestStreak), 5);
      expect(p.stat(Stat.streak), 1);
      expect(p.stat(Stat.correct), 6);
      expect(p.stat(Stat.wrong), 1);
    });

    test('stats and achievements survive a save', () {
      final (p, _) = const HarbouqProgress().finish(HarbouqGame.liar, 'lv1', LevelResult([right(), right()]));
      final back = HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.stats, p.stats);
      expect(back.earned, p.earned);
    });
  });

  test('a level cut short by lost hearts counts the rest as wrong', () {
    final r = LevelResult.cutShort([right(), wrong, wrong, wrong], 6, 60000);
    expect(r.outcomes, hasLength(6));
    expect(r.correct, 1);
    expect(r.stars, 0);
    expect(r.ms, 10000 + 3 * 60000, reason: 'unplayed challenges add no time');
  });

  void checkChoice(ChoiceQuestion q) {
    expect(q.options.length, inInclusiveRange(2, 4), reason: q.id);
    expect(q.options.toSet().length, q.options.length, reason: '${q.id}: an option twice');
    expect(q.options, contains(q.answer), reason: '${q.id}: answer not among options');
    expect(q.explanation, isNotEmpty);
    expect(q.hints, isNotEmpty, reason: q.id);
  }

  group('خدعة حربوق content', () {
    test('every question has its answer among 2–4 distinct options', () {
      final levels = levelsOf('trick');
      expect(levels, hasLength(greaterThanOrEqualTo(3)));
      final ids = <String>{};
      for (final l in levels) {
        expect(l.seconds, greaterThan(0));
        for (final j in l.items) {
          final q = ChoiceQuestion.fromJson(j);
          expect(ids.add(q.id), isTrue, reason: 'duplicate id ${q.id}');
          checkChoice(q);
        }
      }
    });

    test('the right option moves around between plays', () {
      final q = ChoiceQuestion.fromJson(levelsOf('trick').first.items.first);
      final seats = {for (var seed = 0; seed < 40; seed++) q.shuffled(Random(seed)).indexOf(q.answer)};
      expect(seats, hasLength(q.options.length));
    });
  });

  group('تحدي الداهية content', () {
    test('every level has hearts and a hint budget, and every item parses as its game', () {
      final levels = levelsOf('genius');
      expect(levels, isNotEmpty);
      final ids = <String>{};
      for (final l in levels) {
        expect(l.lives, greaterThan(0));
        expect(l.hintBudget, isNotNull);
        expect(l.items.length, greaterThan(l.lives), reason: 'more challenges than hearts');
        final types = <String>{};
        for (final j in l.items) {
          final item = const GeniusSpec().parse(j);
          expect(ids.add(item.id), isTrue, reason: 'duplicate id ${item.id}');
          types.add(j['type'] as String);
          switch (item.inner) {
            case final ChoiceQuestion q:
              checkChoice(q);
            case final LiarPuzzle p:
              expect(p.statements.map((s) => s.who), contains(p.liar), reason: p.id);
          }
        }
        expect(types.length, greaterThan(1), reason: 'a genius level mixes games');
      }
    });

    test('an unknown item type is refused, not silently skipped', () {
      expect(() => const GeniusSpec().parse({'type': 'nope', 'id': 'x'}), throwsFormatException);
    });
  });

  group('emoji games content', () {
    Iterable<Map<String, dynamic>> itemsOf(String game) sync* {
      final levels = levelsOf(game);
      expect(levels, hasLength(greaterThanOrEqualTo(3)), reason: game);
      final ids = <String>{};
      for (final l in levels) {
        expect(l.seconds, greaterThan(0), reason: game);
        for (final j in l.items) {
          expect(ids.add(j['id'] as String), isTrue, reason: 'duplicate id ${j['id']}');
          yield j;
        }
      }
    }

    test('ذاكرتك حديد: distinct pictures, a fair number of misses, a deal of two each', () {
      for (final j in itemsOf('memory')) {
        final b = MemoryBoard.fromJson(j);
        expect(b.pictures.toSet().length, b.pictures.length, reason: '${b.id}: a picture twice');
        expect(b.pictures.length, inInclusiveRange(4, 8), reason: b.id);
        expect(b.misses, greaterThanOrEqualTo(b.pictures.length ~/ 2), reason: b.id);
        final deal = b.deal(Random(1));
        for (final p in b.pictures) {
          expect(deal.where((c) => c == p), hasLength(2), reason: b.id);
        }
      }
    });

    test('وش الناقص: the missing thing was shown, the decoys never were', () {
      for (final j in itemsOf('missing')) {
        final r = MissingRound.fromJson(j);
        expect(r.things.toSet().length, r.things.length, reason: '${r.id}: a thing twice');
        expect(r.things, contains(r.missing), reason: r.id);
        expect(r.decoys, hasLength(3), reason: r.id);
        for (final d in r.decoys) {
          expect(r.things, isNot(contains(d)), reason: '${r.id}: decoy $d was shown');
        }
        expect(r.decoys.toSet().length, 3, reason: r.id);
        expect(r.remaining(), isNot(contains(r.missing)));
        expect(r.remaining(), hasLength(r.things.length - 1));
        expect(r.choices(), containsAll([r.missing, ...r.decoys]));
        expect(r.hints, isNot(anyElement(contains(r.missing))), reason: 'a hint must not give the answer');
      }
    });

    test('اربطها ببعض: every side is unique so each link has one partner', () {
      for (final j in itemsOf('connect')) {
        final b = ConnectBoard.fromJson(j);
        expect(b.pairs.length, inInclusiveRange(3, 6), reason: b.id);
        expect(b.pairs.map((p) => p.a).toSet().length, b.pairs.length, reason: b.id);
        expect(b.pairs.map((p) => p.b).toSet().length, b.pairs.length, reason: b.id);
        expect(b.title, isNotEmpty);
        expect(b.explanation, isNotEmpty);
        final bs = b.shuffledB(Random(3));
        expect(bs.toSet(), b.pairs.map((p) => p.b).toSet());
        expect(List.generate(bs.length, (i) => bs[i] == b.pairs[i].b).every((x) => x), isFalse, reason: 'never straight across');
      }
    });
  });

  test('عين الصقر: differences are clear, apart, and inside the picture', () {
    final levels = levelsOf('eagle_eye');
    expect(levels, hasLength(greaterThanOrEqualTo(3)));
    final ids = <String>{};
    for (final l in levels) {
      for (final j in l.items) {
        final s = EyeScene.fromJson(j);
        expect(ids.add(s.id), isTrue, reason: 'duplicate id ${s.id}');
        expect(File('assets/images/backgrounds/${s.background}.webp').existsSync(), isTrue, reason: s.id);
        for (final t in s.things) {
          expect(t.x, inInclusiveRange(.05, .95), reason: '${s.id} ${t.look}');
          expect(t.y, inInclusiveRange(.08, .92), reason: '${s.id} ${t.look}');
          if (t.look.endsWith('.webp')) expect(File('assets/images/harbouq/eye/${t.look}').existsSync(), isTrue);
        }
        expect(s.diffs.length, inInclusiveRange(3, 6), reason: s.id);
        expect(s.diffs.map((d) => d.thing).toSet().length, s.diffs.length, reason: '${s.id}: one thing changed twice');
        for (final d in s.diffs) {
          expect(d.thing, inInclusiveRange(0, s.things.length - 1), reason: s.id);
          if (d.kind == DiffKind.swap) {
            expect(d.to, isNotNull, reason: s.id);
            expect(d.to, isNot(s.things[d.thing].look), reason: s.id);
          }
          // A tap on the difference finds it, and finds only it.
          final t = s.things[d.thing];
          expect(s.diffAt(t.x, t.y), s.diffs.indexOf(d), reason: '${s.id}: ${t.look}');
          // No other thing sits inside its tap circle, so taps are never ambiguous.
          for (final (k, o) in s.things.indexed) {
            if (k == d.thing) continue;
            final dx = o.x - t.x, dy = (o.y - t.y) / EyeScene.aspect;
            expect(sqrt(dx * dx + dy * dy), greaterThan(s.reach(d)), reason: '${s.id}: ${o.look} too close to ${t.look}');
          }
        }
        expect(s.diffAt(-1, -1), isNull);
        expect(s.explanation, isNotEmpty);
        expect(s.hints, isNotEmpty);
      }
    }
  });

  group('daily challenge', () {
    final content = {for (final g in dailyGames.keys) g: levelsOf(g.id)};

    test('same day, same five; another day, another five; every item parses', () {
      final a = buildDaily(20261210, content), b = buildDaily(20261210, content), c = buildDaily(20261211, content);
      expect(a.items, hasLength(HarbouqNumbers.dailyQuestions));
      expect(jsonEncode(a.items), jsonEncode(b.items));
      expect(jsonEncode(a.items), isNot(jsonEncode(c.items)));
      expect(a.items.map((i) => i['type']).toSet(), hasLength(HarbouqNumbers.dailyQuestions), reason: 'five different games');
      for (var day = 20260101; day < 20260131; day++) {
        for (final j in buildDaily(day, content).items) {
          expect(() => const GeniusSpec().parse(j), returnsNormally, reason: '${j['id']} on $day');
        }
      }
    });

    test('new levels, or another order, change no day', () {
      final more = {
        for (final MapEntry(:key, :value) in content.entries)
          key: [HarbouqLevel(id: 'new', title: 'new', seconds: 10, items: value.last.items), ...value.reversed],
      };
      for (var day = 20270101; day < 20270131; day++) {
        expect(jsonEncode(buildDaily(day, more).items), jsonEncode(buildDaily(day, content).items), reason: '$day');
      }
    });

    test('dates: yesterday across months and years', () {
      expect(yesterdayOf(20261210), 20261209);
      expect(yesterdayOf(20260301), 20260228);
      expect(yesterdayOf(20270101), 20261231);
    });

    test('one play a day counts; days in a row grow the streak, a gap resets it', () {
      final r = LevelResult([right(), right(), wrong]);
      var (p, first) = const HarbouqProgress().finishDaily(20261210, 20261209, r);
      expect(first.baseXp, greaterThan(0));
      expect(p.dailyMarks, '✅✅❌');
      final (same, again) = p.finishDaily(20261210, 20261209, r);
      expect(again.xp, 0);
      expect(same.stat(Stat.dailies), 1);
      (p, _) = p.finishDaily(20261211, 20261210, r);
      expect(p.dailyStreak, 2);
      (p, _) = p.finishDaily(20261214, 20261213, r);
      expect(p.dailyStreak, 1);
      expect(p.stat(Stat.bestDaily), 2);
      expect(dailyShareText(day: 20261210, marks: '✅✅❌', score: 300, streak: 2), contains('✅✅❌'));
    });
  });

  group('friend challenges', () {
    const code = ChallengeCode(game: HarbouqGame.liar, level: 'lv2', score: 420, name: 'أبو سالم', playerId: 'abc123');

    test('a code survives the trip inside a pasted message, Arabic name and all', () {
      final msg = challengeText(code, 2);
      expect(msg, contains('المرحلة 2:'));
      final back = ChallengeCode.find('شوف هذا 👇\n$msg\nيلا!')!;
      expect(back.game, HarbouqGame.liar);
      expect(back.level, 'lv2');
      expect(back.score, 420);
      expect(back.name, 'أبو سالم');
      expect(back.playerId, 'abc123');
      expect(back.isReply, isFalse);
      expect(back.key, code.key);
    });

    test('codes of the version in the store and of this one are the same', () {
      // Made by the version of 27 December 2026, for the second level.
      const old = 'HRB-eyJnIjoibGlhciIsImwiOjEsInMiOjQyMCwibiI6Itij2KjZiCDYs9in2YTZhSIsInAiOiJhYmMxMjMifQ';
      expect(code.encode(), old);
      final back = ChallengeCode.find(old)!;
      expect((back.level, back.key), ('lv2', 'abc123:liar:1:420:'));
    });

    test('a level the older versions never had: this one finds it by its name, they say they are too old', () {
      const fresh = ChallengeCode(game: HarbouqGame.liar, level: 'souq', score: 420, name: 'x', playerId: 'y');
      final back = ChallengeCode.find(fresh.encode())!;
      expect((back.level, back.key), ('souq', 'y:liar:souq:420:'));
      final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(fresh.encode().substring(ChallengeCode.prefix.length))))) as Map;
      expect(j['l'], greaterThan(100), reason: 'they look for a place in a list of three');
    });

    test('an answer carries who it answers and the score it beat', () {
      const reply = ChallengeCode(game: HarbouqGame.liar, level: 'lv2', score: 500, name: 'فيصل', playerId: 'xyz', replyTo: 'abc123', answering: 420);
      final back = ChallengeCode.find(reply.encode())!;
      expect(back.replyTo, 'abc123');
      expect(back.answering, 420);
    });

    test('junk and damaged codes are refused, not crashed on', () {
      expect(ChallengeCode.find('ما فيه كود'), isNull);
      expect(ChallengeCode.find('HRB-!!!'), isNull);
      expect(ChallengeCode.find('HRB-abcd'), isNull);
      final mystery = ChallengeCode(game: HarbouqGame.mystery, level: 'lv1', score: 1, name: 'x', playerId: 'y').encode();
      expect(ChallengeCode.find(mystery), isNull, reason: 'cases are not level games');
    });

    test('a duel pays once per code and keeps the record', () {
      var (p, r) = const HarbouqProgress().duel(code: code.key, friendId: 'abc123', friendName: 'أبو سالم', mine: 500, theirs: 420);
      expect(r.baseXp, 15 + 25);
      expect(r.achievements.map((a) => a.id), contains('friend_win'));
      expect(p.friends['abc123']!.wins, 1);
      final (same, again) = p.duel(code: code.key, friendId: 'abc123', friendName: 'أبو سالم', mine: 500, theirs: 420);
      expect(again.xp, 0, reason: 'the same code never pays twice');
      expect(same.friends['abc123']!.duels, 1);
      (p, r) = p.duel(code: 'other', friendId: 'abc123', friendName: 'أبو سالم', mine: 100, theirs: 420);
      expect(r.baseXp, 15);
      expect(p.friends['abc123']!.losses, 1);
      final back = HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.friends['abc123']!.duels, 2);
      expect(back.seenCodes, containsAll([code.key, 'other']));
    });
  });

  test('حربوق never repeats a line twice in a row', () {
    for (final e in HarbouqEvent.values) {
      if (HarbouqLines.lines[e]!.length < 2) continue;
      var last = HarbouqLines.line(e);
      for (var i = 0; i < 30; i++) {
        final next = HarbouqLines.line(e);
        expect(next, isNot(last));
        last = next;
      }
    }
  });

  test('a daily started and left unfinished still counts', () async {
    final store = HarbouqStore.memory();
    await store.startDaily(20261210);
    expect(store.progress.dailyLeftOpen, isTrue);
    expect(store.progress.dailyDoneOn(20261210), isFalse);
    expect(await settleOpenDaily(store), isTrue);
    final p = store.progress;
    expect(p.dailyDoneOn(20261210), isTrue);
    expect(p.dailyLeftOpen, isFalse);
    expect(p.dailyScore, 0);
    expect(p.dailyMarks, '❌' * HarbouqNumbers.dailyQuestions);
    expect(await settleOpenDaily(store), isFalse);
    // Starting again the same day changes nothing.
    expect(p.startDaily(20261210), same(p));
  });
}
