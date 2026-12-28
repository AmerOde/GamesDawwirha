import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/saves.dart';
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

  test('the liar does not keep the same seat: statements are shuffled each play', () {
    final p = LiarPuzzle.fromJson(levelsOf('liar').first.items.first);
    final seats = {for (var seed = 0; seed < 40; seed++) p.shuffled(Random(seed)).indexWhere((s) => s.who == p.liar)};
    expect(seats, hasLength(p.statements.length));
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

  test('the right option moves around between plays', () {
    final q = ChoiceQuestion.fromJson(levelsOf('trick').first.items.first);
    final seats = {for (var seed = 0; seed < 40; seed++) q.shuffled(Random(seed)).indexOf(q.answer)};
    expect(seats, hasLength(q.options.length));
  });

  /// Every challenge of a game, read.
  List<C> all<C>(String game, C Function(Map<String, dynamic>) parse) => [
    for (final l in levelsOf(game))
      for (final j in l.items) parse(j),
  ];

  test('ذاكرتك حديد: two cards of each picture are dealt', () {
    for (final b in all('memory', MemoryBoard.fromJson)) {
      final deal = b.deal(Random(1));
      for (final p in b.pictures) {
        expect(deal.where((c) => c == p), hasLength(2), reason: b.id);
      }
    }
  });

  test('وش الناقص: only the missing thing is gone, and no hint names it', () {
    for (final r in all('missing', MissingRound.fromJson)) {
      expect(r.remaining(), unorderedEquals([...r.things]..remove(r.missing)), reason: r.id);
      expect(r.choices(), unorderedEquals([r.missing, ...r.decoys]), reason: r.id);
      expect(r.hints, isNot(anyElement(contains(r.missing))), reason: r.id);
    }
  });

  test('اربطها ببعض: the links are never all straight across', () {
    for (final b in all('connect', ConnectBoard.fromJson)) {
      final right = [for (final p in b.pairs) p.b];
      final shown = b.shuffledB(Random(3));
      expect(shown, unorderedEquals(right), reason: b.id);
      expect(shown, isNot(right), reason: b.id);
    }
  });

  test('عين الصقر: a tap finds the difference under it, and nothing where there is none', () {
    for (final s in all('eagle_eye', EyeScene.fromJson)) {
      for (final (i, d) in s.diffs.indexed) {
        expect(s.diffAt(s.things[d.thing].x, s.things[d.thing].y), i, reason: s.id);
      }
      expect(s.diffAt(-1, -1), isNull);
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

    test('another game stands in for one that is off, and the rest stay as they were', () {
      final off = Remote.read({HarbouqGame.liar.switchName: 'false'});
      var without = 0;
      for (var day = 20270101; day < 20270131; day++) {
        final usual = buildDaily(day, content).items, now = buildDaily(day, content, remote: off).items;
        expect(now, hasLength(HarbouqNumbers.dailyQuestions), reason: '$day');
        expect(now.map((i) => i['type']), isNot(contains('liar')));
        final kept = [
          for (final i in usual)
            if (i['type'] != 'liar') jsonEncode(i),
        ];
        expect(now.take(kept.length).map(jsonEncode), kept, reason: '$day');
        if (kept.length == usual.length) without++;
      }
      expect(without, inExclusiveRange(0, 30), reason: 'or this test says little');
    });

    test('the files of its games are on their way at once', () async {
      final files = SlowFiles();
      expect((await loadDaily(files, 20270101)).items, buildDaily(20270101, content).items);
      expect(files.most, dailyGames.length);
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

  group('what is paid, when the console says otherwise', () {
    final good = LevelResult([right(), right(), right()]);
    final dials = Remote.read({
      'xp_per_correct': '3',
      'xp_correct_cap': '8',
      'xp_new_star': '10',
      'xp_first_clear': '50',
      'xp_daily': '70',
      'xp_daily_streak': '1',
      'xp_duel': '5',
      'xp_duel_win': '6',
    });
    final from = DateTime.utc(2027, 2, 8), to = DateTime.utc(2027, 3, 10);
    final triple = Remote.read({
      'event': jsonEncode({'title': 'x', 'emoji': '🌙', 'line': 'x', 'from': from.toIso8601String(), 'to': to.toIso8601String(), 'xp': 3}),
    });

    /// The XP of each way to earn it, without the achievements'.
    List<int> paid(Remote remote) {
      const p = HarbouqProgress();
      return [
        p.finish(HarbouqGame.liar, 'lv1', good, remote: remote).$2.baseXp,
        p.finishDaily(20270210, 20270209, good, remote: remote).$2.baseXp,
        p.solveCase(oldStars: 0, stars: 3, remote: remote).$2.baseXp,
        p.duel(code: 'a', friendId: 'b', friendName: 'c', mine: 2, theirs: 1, remote: remote).$2.baseXp,
      ];
    }

    test('every number is the console’s', () {
      final stars = good.stars;
      expect(paid(const Remote()), [6 + 15 * stars + 25, 30 + 6 + 5, 2 + 45 + 25, 15 + 25]);
      expect(paid(dials), [8 + 10 * stars + 50, 70 + 8 + 1, 3 + 30 + 50, 5 + 6]);
    });

    test('an event pays so many times as much while it lasts, achievements aside', () {
      final usual = paid(const Remote());
      withClock(Clock.fixed(DateTime.utc(2027, 2, 20)), () {
        expect(paid(triple), [for (final xp in usual) xp * 3]);
        final (p, r) = const HarbouqProgress().finish(HarbouqGame.liar, 'lv1', good, remote: triple);
        expect((r.times, r.achievements.isNotEmpty), (3, true));
        expect(p.xp, r.baseXp + r.achievements.fold(0, (s, a) => s + a.xp));
        expect(p.bonus(r.baseXp).$2.baseXp, r.baseXp, reason: 'an ad doubles what was paid, not three times that');
      });
      withClock(Clock.fixed(DateTime.utc(2027, 3, 11)), () => expect(paid(triple), usual));
    });

    test('a store asks what is paid at the moment something is earned', () async {
      var now = const Remote();
      final store = HarbouqStore(const Saves.nowhere(), remote: () => now);
      expect((await store.duel(code: '1', friendId: 'b', friendName: 'c', mine: 1, theirs: 2)).baseXp, 15);
      now = dials;
      expect((await store.duel(code: '2', friendId: 'b', friendName: 'c', mine: 1, theirs: 2)).baseXp, 5);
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
