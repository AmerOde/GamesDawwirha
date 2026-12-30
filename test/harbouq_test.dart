import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/saves.dart';
import 'package:majlis/harbouq/daily/harbouq_daily.dart';
import 'package:majlis/harbouq/engine/achievements.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/engine/ranks.dart';
import 'package:majlis/harbouq/engine/scoring.dart';
import 'package:majlis/harbouq/friends/challenge_code.dart';
import 'package:majlis/harbouq/games/eagle_eye.dart';
import 'package:majlis/harbouq/games/liar.dart';
import 'package:majlis/harbouq/games/threads.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/host/harbouq_lines.dart';
import 'package:majlis/harbouq/make/mixer.dart';
import 'package:majlis/harbouq/road/road.dart';
import 'package:majlis/harbouq/scene/scene.dart';
import 'package:majlis/harbouq/suspects.dart';
import 'package:majlis/widgets/portrait_frame.dart';

import 'content_helpers.dart';

ChallengeOutcome right({int ms = 10000, int hints = 0, int free = 0, HarbouqGame? game}) =>
    ChallengeOutcome(correct: true, ms: ms, limitMs: 60000, hints: hints, free: free, game: game);
const wrong = ChallengeOutcome(correct: false, ms: 60000, limitMs: 60000);

const road = HarbouqGame.road;

void main() {
  test('the stops keep their names: saves and challenge codes go by them', () async {
    final all = await Road.load(Files());
    expect([for (final c in all.chapters) c.id], ['majlis', 'hara', 'barr', 'madina', 'bayt', 'masrah']);
    for (final c in all.chapters) {
      expect([for (final s in c.stops) s.id], [for (var i = 1; i <= 8; i++) '${c.id}_$i']);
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
      expect(right(ms: 60000, hints: 2, free: 1).score, 75, reason: 'the free one costs nothing');
      expect(right(ms: 1000, hints: 1, free: 1).fast, isFalse);
    });

    test('stars: none under half right, three for a fast clean run', () {
      expect(LevelResult([right(), wrong, wrong, wrong]).stars, 0);
      expect(LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]).stars, 3);
      expect(LevelResult([right(ms: 59000), right(ms: 59000), wrong, wrong]).stars, 1);
      expect(LevelResult([right(ms: 1000), right(ms: 1000), right(ms: 1000), wrong]).stars, 2);
    });

    test('a run without an end has its stars for how many were solved', () {
      for (final (solved, stars) in [(4, 0), (5, 1), (9, 1), (10, 2), (19, 2), (20, 3), (31, 3)]) {
        expect(LevelResult([for (var i = 0; i < solved; i++) right(), wrong, wrong, wrong], run: true).stars, stars, reason: '$solved');
      }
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

    test('the next stop opens only after a star', () {
      var p = const HarbouqProgress();
      expect(p.isOpen(road, 'majlis_1', before: null), isTrue);
      expect(p.isOpen(road, 'majlis_2', before: 'majlis_1'), isFalse);
      (p, _) = p.finish(road, 'majlis_1', LevelResult([right(), wrong, wrong, wrong]));
      expect(p.isOpen(road, 'majlis_2', before: 'majlis_1'), isFalse);
      (p, _) = p.finish(road, 'majlis_1', LevelResult([right(), right(), wrong, wrong]));
      expect(p.isOpen(road, 'majlis_2', before: 'majlis_1'), isTrue);
    });

    test('a stop once passed stays open, whatever is put before it', () {
      final (p, _) = const HarbouqProgress().finish(road, 'majlis_2', LevelResult([right(), right()]));
      expect(p.isOpen(road, 'majlis_2', before: 'a_new_one'), isTrue);
      expect(p.isOpen(road, 'a_new_one', before: 'majlis_1'), isFalse);
    });

    test('the road goes on at the first stop without a star, over the end of a chapter as well', () async {
      final all = await Road.load(Files());
      var p = const HarbouqProgress();
      final stops = all.stops.toList();
      for (final (i, s) in stops.indexed) {
        expect(all.next(p), s);
        expect([
          for (final other in stops)
            if (all.isOpen(other, p)) other,
        ], stops.take(i + 1));
        expect(all.after(s.id), stops.elementAtOrNull(i + 1));
        expect(all.before(s.id), i == 0 ? null : stops[i - 1]);
        (p, _) = p.finish(road, s.id, LevelResult([right()]), boss: s.boss);
        expect(Road.isDone(all.chapterOf(s), p), s.boss, reason: '${s.id}: the last stop of a chapter is its great case');
      }
      expect(all.next(p), isNull);
      expect(p.stat(Stat.treasures), all.chapters.length);
      expect((all.byId('nowhere'), all.after('nowhere'), all.before('nowhere')), (null, null, null));
    });

    test('where a game is switched off, another one stands in for it all along the road', () async {
      final usual = (await Road.load(Files())).stops.toList();
      for (final off in HarbouqGame.puzzles) {
        final remote = Remote.read({off.switchName: 'false'});
        final now = (await Road.load(Files(), remote: remote)).stops.toList(), again = (await Road.load(Files(), remote: remote)).stops.toList();
        expect([for (final s in now) s.id], [for (final s in usual) s.id], reason: off.id);
        for (final (i, s) in now.indexed) {
          expect(s.items, hasLength(usual[i].items.length), reason: s.id);
          for (final (n, item) in s.items.indexed) {
            expect(item.game, isNot(off), reason: '${s.id} without ${off.id}');
            final was = usual[i].items[n];
            if (was.game != off) expect(jsonEncode(item.toJson()), jsonEncode(was.toJson()));
            expect(jsonEncode(item.toJson()), jsonEncode(again[i].items[n].toJson()), reason: 'the same each time');
          }
        }
      }
    });

    test('replaying a cleared level pays little: no farming', () {
      final perfect = LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]);
      var p = const HarbouqProgress();
      final LevelReward first;
      (p, first) = p.finish(road, 'majlis_1', perfect);
      expect(first.firstClear, isTrue);
      expect(first.baseXp, 8 + 45 + 25);
      final LevelReward again;
      (p, again) = p.finish(road, 'majlis_1', perfect);
      expect(again.baseXp, 8);
      expect(again.newStars, 0);
      expect(p.record(road, 'majlis_1').plays, 2);
      expect(p.totalStars, 3);
    });

    test('best stars and score are kept, never lowered', () {
      var p = const HarbouqProgress();
      (p, _) = p.finish(road, 'majlis_1', LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]));
      (p, _) = p.finish(road, 'majlis_1', LevelResult([right(), right(), wrong, wrong]));
      expect(p.record(road, 'majlis_1').stars, 3);
      expect(p.record(road, 'majlis_1').best, greaterThan(500));
    });

    test('progress survives a save and reload', () async {
      var p = const HarbouqProgress();
      (p, _) = p.finish(road, 'majlis_2', LevelResult([right(), right()]));
      final back = HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.xp, p.xp);
      expect(back.record(road, 'majlis_2').stars, 3);
      expect(back.lenses, p.lenses);
      expect((back.lastGame, back.lastLevel), ('road', 'majlis_2'));
    });
  });

  group('what the XP is good for', () {
    final perfect = LevelResult([for (var i = 0; i < 4; i++) right(ms: 1000)]);

    test('every level brings a present, and none of them twice', () {
      expect(giftOf(1), isNull);
      final all = giftsUpTo(lastGift).toList();
      expect([for (final g in all) g.level], [for (var n = 2; n <= lastGift; n++) n]);
      expect([for (final g in all) ?g.frame], unorderedEquals(PortraitFrame.values));
      expect([for (final g in all) ?g.perk], unorderedEquals(Perk.values));
      for (final g in [...all, giftOf(40)!]) {
        expect([g.frame != null, g.perk != null, g.lenses > 0].where((one) => one), hasLength(1), reason: '${g.level}');
        expect(g.title, isNotEmpty);
        expect(g.says, isNotEmpty);
      }
      for (final f in PortraitFrame.values) {
        expect(giftOf(levelOf(f))!.frame, f);
      }
    });

    test('a level that is reached gives its present at once, and the lenses are counted', () {
      const p = HarbouqProgress(xp: 95, lenses: 2);
      final (now, r) = p.finish(road, 'majlis_1', perfect, chest: 4);
      expect((r.levelUp, now.playerLevel), (2, 2));
      expect([for (final g in r.gifts) g.level], [2]);
      expect((r.chest, r.lenses), (4, 4 + giftOf(2)!.lenses));
      expect(now.lenses, 2 + r.lenses);
      final (again, twice) = now.finish(road, 'majlis_1', perfect, chest: 4);
      expect((twice.chest, twice.lenses, twice.gifts.length), (0, 0, 0), reason: 'a chest is opened once');
      expect(again.lenses, now.lenses);
    });

    test('two levels at once bring both presents', () {
      final (p, r) = const HarbouqProgress(xp: 90).finish(road, 'majlis_8', perfect, boss: true, remote: Remote.read({'xp_first_clear': '200'}));
      expect(p.playerLevel, greaterThan(2));
      expect([for (final g in r.gifts) g.level], [for (var n = 2; n <= p.playerLevel; n++) n]);
      expect((r.treasure, p.stat(Stat.treasures)), (true, 1));
      expect(p.frames, contains(PortraitFrame.copper));
    });

    test('what a rank makes easier stays, and those below it are still there', () {
      HarbouqProgress at(int level) => HarbouqProgress(xp: HarbouqProgress.xpToReach(level));
      expect([for (final perk in Perk.values) at(3).has(perk)], everyElement(isFalse));
      expect((at(4).has(Perk.time), at(4).has(Perk.spare)), (true, false));
      expect([for (final perk in Perk.values) at(20).has(perk)], everyElement(isTrue));
      expect(at(2).frames, isEmpty);
      expect(at(18).frames, PortraitFrame.values.toSet());
    });

    test('a hint takes a lens, and there are some again on every new day', () {
      var p = const HarbouqProgress().onDay(20261230);
      expect(p.lenses, HarbouqNumbers.lenses);
      for (var i = 0; i < 9; i++) {
        p = p.withLensUsed();
      }
      expect(p.lenses, 0);
      expect(p.onDay(20261230).lenses, 0, reason: 'the same day');
      expect(p.onDay(20261229).lenses, 0, reason: 'a clock that was set back');
      expect(p.onDay(20261231).lenses, HarbouqNumbers.lensesADay);
      expect(p.copyWith(lenses: 30).onDay(20261231).lenses, 30, reason: 'never fewer than there were');
    });

    test('who played before there were lenses gets those of the ranks they have', () {
      final old = HarbouqProgress.fromJson(const {'xp': 1100});
      expect(old.playerLevel, 5);
      expect(old.lenses, HarbouqNumbers.lenses + giftOf(2)!.lenses + giftOf(5)!.lenses);
      expect(HarbouqProgress.fromJson(old.withLensUsed().toJson()).lenses, old.lenses - 1, reason: 'and only once');
    });

    test('a run pays for all that was solved, and more for a new star', () {
      final ten = LevelResult([for (var i = 0; i < 10; i++) right(game: HarbouqGame.safe), wrong, wrong, wrong], run: true);
      var (p, r) = const HarbouqProgress().finishRun(HarbouqGame.safe, ten);
      expect(r.baseXp, 10 * 2 * HarbouqNumbers.xpRunTimes + 2 * HarbouqNumbers.xpPerNewStar);
      expect((r.newBest, p.runOf(HarbouqGame.safe).most, p.solvedIn(HarbouqGame.safe)), (true, 10, 10));
      expect(p.lastLevel, isNull, reason: 'it goes on along the road');
      (p, r) = p.finishRun(HarbouqGame.safe, LevelResult([right(game: HarbouqGame.safe), wrong, wrong, wrong], run: true));
      expect((r.baseXp, r.newBest), (2 * HarbouqNumbers.xpRunTimes, false));
      expect((p.runOf(HarbouqGame.safe).most, p.runOf(HarbouqGame.safe).stars, p.runOf(HarbouqGame.safe).plays), (10, 2, 2));
    });

    test('the parts of the story that were told are remembered', () {
      final p = const HarbouqProgress().hearing('majlis_opening').hearing('rules_safe').hearing('majlis_opening');
      expect(HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>).told, {'majlis_opening', 'rules_safe'});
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

    test('one for a game of each kind: solving all six', () {
      var p = const HarbouqProgress();
      for (final (i, g) in HarbouqGame.puzzles.indexed) {
        final LevelReward r;
        (p, r) = p.finish(road, 'majlis_$i', LevelResult([right(game: g)]));
        expect(r.achievements.map((a) => a.id).contains('six_games'), i == HarbouqGame.puzzles.length - 1, reason: g.id);
      }
      expect(p.gamesPlayed, 6);
    });

    test('ids are unique and every goal is reachable', () {
      expect(achievements.map((a) => a.id).toSet(), hasLength(achievements.length));
      for (final a in achievements) {
        expect(a.goal, greaterThan(0), reason: a.id);
      }
    });

    test('a first clean, perfect level unlocks its achievements once, with their XP', () {
      final (p, r) = const HarbouqProgress().finish(road, 'majlis_1', LevelResult([right(), right(), right(), right()]));
      final ids = r.achievements.map((a) => a.id);
      expect(ids, containsAll(['first_clear', 'perfect_1', 'no_hints']));
      expect(r.xp, r.baseXp + r.achievements.fold(0, (s, a) => s + a.xp));
      expect(p.earned, containsAll(ids));
      final (_, again) = p.finish(road, 'majlis_1', LevelResult([right(), right(), right(), right()]));
      expect(again.achievements, isEmpty, reason: 'never unlocked twice');
    });

    test('the run of right answers carries across levels and breaks on a wrong one', () {
      var p = const HarbouqProgress();
      (p, _) = p.finish(road, 'majlis_1', LevelResult([right(), right(), right()]));
      (p, _) = p.finish(road, 'majlis_2', LevelResult([right(), right(), wrong, right()]));
      expect(p.stat(Stat.bestStreak), 5);
      expect(p.stat(Stat.streak), 1);
      expect(p.stat(Stat.correct), 6);
      expect(p.stat(Stat.wrong), 1);
    });

    test('stats and achievements survive a save', () {
      final (p, _) = const HarbouqProgress().finish(road, 'majlis_1', LevelResult([right(), right()]));
      final back = HarbouqProgress.fromJson(jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>);
      expect(back.stats, p.stats);
      expect(back.earned, p.earned);
    });
  });

  test('a level cut short by lost hearts counts the rest as wrong', () {
    final r = LevelResult.cutShort([right(), wrong, wrong, wrong], 6);
    expect(r.outcomes, hasLength(6));
    expect(r.correct, 1);
    expect(r.stars, 0);
    expect(r.ms, 10000 + 3 * 60000, reason: 'unplayed challenges add no time');
  });

  test('عين الصقر: a tap finds the change under it, and nothing where there is none', () async {
    final all = await Road.load(Files());
    final eyes = [
      for (final s in all.stops)
        for (final i in s.items)
          if (i.inner case final EyePuzzle p) p,
    ];
    expect(eyes, hasLength(greaterThan(12)));
    for (final p in eyes) {
      for (final (i, c) in p.changes.indexed) {
        for (final at in p.placesOf(c.thing)) {
          expect(p.changeAt(at.center.dx, at.center.dy), i, reason: '${p.id}: ${p.told(c)}');
        }
      }
      expect(p.changeAt(-1, -1), isNull);
      for (var t = 0; t < p.scene.things.length; t++) {
        if (p.changes.any((c) => c.thing == t)) continue;
        final at = p.scene.shareOf(p.scene.things[t]).center;
        expect(p.changeAt(at.dx, at.dy), isNull, reason: '${p.id}: ${p.scene.things[t].what.title} is as it was');
      }
      expect(p.before.things.length + p.changes.where((c) => c.kind == ChangeKind.extra).length, p.scene.things.length, reason: p.id);
      expect(p.after.things.length + p.changes.where((c) => c.kind == ChangeKind.gone).length, p.scene.things.length, reason: p.id);
    }
  });

  test('what is made up is never about the two behind the mask', () async {
    final pools = await Pools.load(Files());
    for (final game in [HarbouqGame.liar, HarbouqGame.threads]) {
      final run = Run(game, 20270208, pools);
      for (var i = 0; i < 40; i++) {
        final people = switch (run.at(i).inner) {
          final LiarPuzzle p when !pools.stories.contains(p) => [for (final s in p.statements) s.who],
          final ThreadsPuzzle p => p.people,
          _ => const <Suspect>[],
        };
        expect(people, isNot(contains(Suspect.abuNasser)));
        expect(people, isNot(contains(Suspect.badr)));
      }
    }
  });

  test('مين الكذّاب؟: who is wanted is one of those who speak', () async {
    final all = await Road.load(Files()), written = (await Pools.load(Files())).stories;
    final liars = [
      ...written,
      for (final s in all.stops)
        for (final i in s.items)
          if (i.inner case final LiarPuzzle p) p,
    ];
    expect(liars, hasLength(greaterThan(25)));
    for (final p in liars) {
      expect(p.statements.where((s) => s.who == p.wanted), hasLength(1), reason: p.id);
    }
  });

  group('daily challenge', () {
    late final Pools pools;
    setUpAll(() async => pools = await Pools.load(Files()));
    List<String> told(HarbouqLevel l) => [for (final i in l.items) jsonEncode(i.toJson())];

    test('same day, same five; another day, another five', () {
      final a = buildDaily(20261210, pools), b = buildDaily(20261210, pools), c = buildDaily(20261211, pools);
      expect(a.items, hasLength(HarbouqNumbers.dailyQuestions));
      expect((a.lives, a.hintBudget), (0, HarbouqNumbers.dailyHints));
      expect(told(a), told(b));
      expect(told(a), isNot(told(c)));
      expect(a.items.map((i) => i.game).toSet(), hasLength(HarbouqNumbers.dailyQuestions), reason: 'five different games');
    });

    // The same on every phone means the same as here as well: friends compare
    // their days. When this fails, the makers or the written challenges have
    // changed, and with them all the days to come: that is fine between two
    // versions of the game, but it should be known.
    test('a day of this version is what it was', () {
      expect([for (final i in buildDaily(20270208, pools).items) (i.game.id, i.explanation)], _firstOfRamadan);
    });

    test('another game stands in for one that is off, and the rest stay as they were', () {
      final off = Remote.read({HarbouqGame.liar.switchName: 'false'});
      for (var day = 20270101; day < 20270131; day++) {
        final usual = buildDaily(day, pools).items, now = buildDaily(day, pools, remote: off).items;
        expect(now, hasLength(HarbouqNumbers.dailyQuestions), reason: '$day');
        expect(now.map((i) => i.game).toSet(), {...HarbouqGame.puzzles}..remove(HarbouqGame.liar), reason: '$day');
        for (final item in usual.where((i) => i.game != HarbouqGame.liar)) {
          expect(now.map((i) => jsonEncode(i.toJson())), contains(jsonEncode(item.toJson())), reason: '$day');
        }
      }
    });

    test('with most of the games off it is shorter, and never empty of what is on', () {
      final off = Remote.read({for (final g in HarbouqGame.puzzles.skip(2)) g.switchName: 'false'});
      expect(buildDaily(20270101, pools, remote: off).items.map((i) => i.game), HarbouqGame.puzzles.take(2));
    });

    test('the files with what was written for it are on their way at once', () async {
      final files = SlowFiles();
      await Pools.load(files);
      expect(files.most, Pools.games.length);
      final roads = SlowFiles();
      await Road.load(roads);
      expect(roads.most, 2);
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
      final shared = dailyShareText(day: 20261210, marks: '✅✅❌', score: 300, streak: 2);
      expect(shared, allOf(contains('✅✅❌'), contains('🔥 يومين ورا بعض')));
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
        p.finish(road, 'majlis_1', good, remote: remote).$2.baseXp,
        p.finishRun(HarbouqGame.genius, LevelResult(good.outcomes, run: true), remote: remote).$2.baseXp,
        p.finishDaily(20270210, 20270209, good, remote: remote).$2.baseXp,
        p.solveCase(oldStars: 0, stars: 3, remote: remote).$2.baseXp,
        p.duel(code: 'a', friendId: 'b', friendName: 'c', mine: 2, theirs: 1, remote: remote).$2.baseXp,
      ];
    }

    test('every number is the console’s', () {
      final stars = good.stars;
      expect(paid(const Remote()), [6 + 15 * stars + 25, 3 * 2 * 2, 30 + 6 + 5, 2 + 45 + 25, 15 + 25]);
      expect(paid(dials), [8 + 10 * stars + 50, 3 * 3 * 2, 70 + 8 + 1, 3 + 30 + 50, 5 + 6]);
    });

    test('an event pays so many times as much while it lasts, achievements aside', () {
      final usual = paid(const Remote());
      withClock(Clock.fixed(DateTime.utc(2027, 2, 20)), () {
        expect(paid(triple), [for (final xp in usual) xp * 3]);
        final (p, r) = const HarbouqProgress().finish(road, 'majlis_1', good, remote: triple);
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
    const code = ChallengeCode(gameId: 'road', level: 'majlis_2', score: 420, name: 'أبو سالم', playerId: 'abc123');

    test('a code survives the trip inside a pasted message, Arabic name and all', () {
      final msg = challengeText(code, title: 'الدلّة الناقصة');
      expect(msg, contains('محطة «الدلّة الناقصة»'));
      final back = ChallengeCode.find('شوف هذا 👇\n$msg\nيلا!')!;
      expect(back.game, HarbouqGame.road);
      expect(back.level, 'majlis_2');
      expect(back.score, 420);
      expect(back.name, 'أبو سالم');
      expect(back.playerId, 'abc123');
      expect((back.isReply, back.isPlayable, back.seed, back.solved), (false, true, null, null));
      expect(back.key, code.key);
    });

    test('a run is found by its seed, with what made it easier', () {
      const run = ChallengeCode(gameId: 'genius', level: 's471100', score: 900, solved: 8, aids: {Perk.heart, Perk.time}, name: 'x', playerId: 'y');
      final back = ChallengeCode.find(challengeText(run))!;
      expect((back.game, back.seed, back.solved, back.isPlayable), (HarbouqGame.genius, 471100, 8, true));
      expect(back.aids, {Perk.heart, Perk.time});
      expect(challengeText(run), contains('وحل 8'));
      expect(Run.seedOf(Run(HarbouqGame.genius, 471100, const Pools()).id), 471100);
    });

    test('a code of the version in the store is read, and it is known that it can no longer be played', () {
      // Made by the version of 27 December 2026, for the second level of a game.
      const old = 'HRB-eyJnIjoibGlhciIsImwiOjEsInMiOjQyMCwibiI6Itij2KjZiCDYs9in2YTZhSIsInAiOiJhYmMxMjMifQ';
      final back = ChallengeCode.find(old)!;
      expect((back.game, back.level, back.key), (HarbouqGame.liar, 'lv2', 'abc123:liar:1:420:'));
      expect(back.isPlayable, isFalse);
      const gone = ChallengeCode(gameId: 'memory', level: 'lv1', score: 1, name: 'x', playerId: 'y');
      final there = ChallengeCode.find(gone.encode())!;
      expect((there.game, there.isPlayable), (null, false), reason: 'a game there no longer is');
      expect(back.encode(), old, reason: 'an answer to it is still understood by whoever sent it');
    });

    test('what the older versions never had: they say that they are too old', () {
      final back = ChallengeCode.find(code.encode())!;
      expect((back.level, back.key), ('majlis_2', 'abc123:road:majlis_2:420:'));
      final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(code.encode().substring(ChallengeCode.prefix.length))))) as Map;
      expect(j['l'], greaterThan(100), reason: 'they look for a place in a list of three');
    });

    test('an answer carries who it answers and the score it beat', () {
      const reply = ChallengeCode(gameId: 'road', level: 'majlis_2', score: 500, name: 'فيصل', playerId: 'xyz', replyTo: 'abc123', answering: 420);
      final back = ChallengeCode.find(reply.encode())!;
      expect(back.replyTo, 'abc123');
      expect(back.answering, 420);
      expect(challengeText(reply, title: 'x'), contains('ردّ على تحدّيك'));
    });

    test('junk and damaged codes are refused, not crashed on', () {
      expect(ChallengeCode.find('ما فيه كود'), isNull);
      expect(ChallengeCode.find('HRB-!!!'), isNull);
      expect(ChallengeCode.find('HRB-abcd'), isNull);
      for (final (game, level) in [('mystery', 's1234'), ('genius', 'lv1'), ('safe', 's'), ('safe', 's99999999999'), ('chess', 's1234')]) {
        final code = ChallengeCode.find(ChallengeCode(gameId: game, level: level, score: 1, name: 'x', playerId: 'y').encode())!;
        expect(code.isPlayable, isFalse, reason: '$game $level');
      }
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

/// تحدي اليوم of 8 February 2027.
const _firstOfRamadan = [
  ('eagle_eye', 'السلّة اختفت، الدبدوب زاد، القيتار لفّ وجهه'),
  ('witness', 'رصّة الكتب مع لولوة، القطة مع أبو راشد'),
  ('liar', 'دانة تكذب: الصبّارة كانت موجودة.'),
  ('safe', 'الرموز من اليسار: الصقر، الجمل، المفتاح. الأخضر بمكانه، والأصفر بغير مكانه.'),
  ('threads', 'ريم كانت بالملعب، ومعها الهدية. هي اللي حطت ملح بالشاهي بدال السكر!'),
];
