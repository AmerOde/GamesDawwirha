import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/saves.dart';
import '../../widgets/portrait_frame.dart';
import '../harbouq_game.dart';
import 'achievements.dart';
import 'ranks.dart';
import 'scoring.dart';

/// Best result on one level.
@immutable
class LevelRecord {
  const LevelRecord({this.stars = 0, this.best = 0, this.plays = 0, this.most = 0});

  factory LevelRecord.fromJson(Map<String, dynamic> j) =>
      LevelRecord(stars: j['s'] as int? ?? 0, best: j['b'] as int? ?? 0, plays: j['p'] as int? ?? 0, most: j['m'] as int? ?? 0);

  final int stars;
  final int best;
  final int plays;

  /// The most that were solved in one run, where there is no end.
  final int most;

  Map<String, dynamic> toJson() => {'s': stars, 'b': best, 'p': plays, if (most > 0) 'm': most};
}

/// What a finished level (or case, daily, friend challenge) earned.
@immutable
class LevelReward {
  const LevelReward({
    required this.xp,
    required this.newStars,
    required this.firstClear,
    required this.newBest,
    required this.levelUp,
    this.achievements = const [],
    this.times = 1,
    this.lenses = 0,
    this.chest = 0,
    this.gifts = const [],
    this.treasure = false,
  });

  /// Nothing: it was paid for before.
  const LevelReward.none() : this(xp: 0, newStars: 0, firstClear: false, newBest: false, levelUp: null);

  final int xp;
  final int newStars;
  final bool firstClear;
  final bool newBest;

  /// The player's level after this reward, if it went up; null otherwise.
  final int? levelUp;

  /// Achievements unlocked by it; their XP is already in [xp].
  final List<Achievement> achievements;

  /// How many times the usual the play paid, during an event.
  final int times;

  /// All the lenses that came with it, and how many of them lay in a chest.
  final int lenses, chest;

  /// The presents of the ranks it led to.
  final List<Gift> gifts;

  /// It was the end of a chapter: what was stolen there is back.
  final bool treasure;

  /// The XP for the play itself, without the achievements'.
  int get baseXp => xp - achievements.fold(0, (s, a) => s + a.xp);
}

/// A friend met through challenge codes, and how the duels went.
@immutable
class FriendRecord {
  const FriendRecord({required this.name, this.wins = 0, this.losses = 0, this.draws = 0, this.lastScore = 0});

  factory FriendRecord.fromJson(Map<String, dynamic> j) => FriendRecord(
    name: j['n'] as String? ?? '؟',
    wins: j['w'] as int? ?? 0,
    losses: j['l'] as int? ?? 0,
    draws: j['d'] as int? ?? 0,
    lastScore: j['s'] as int? ?? 0,
  );

  final String name;

  /// From the player's side: duels won, lost, tied against this friend.
  final int wins, losses, draws;

  /// The friend's score in the last challenge seen.
  final int lastScore;

  int get duels => wins + losses + draws;

  Map<String, dynamic> toJson() => {'n': name, 'w': wins, 'l': losses, 'd': draws, 's': lastScore};
}

/// Everything حربوق's world remembers, kept on the phone.
@immutable
class HarbouqProgress {
  const HarbouqProgress({
    this.xp = 0,
    this.levels = const {},
    this.lastGame,
    this.lastLevel,
    this.stats = const {},
    this.earned = const {},
    this.name,
    this.playerId,
    this.dailyDay = 0,
    this.dailyStreak = 0,
    this.dailyScore = 0,
    this.dailyMarks = '',
    this.dailyStarted = 0,
    this.friends = const {},
    this.seenCodes = const {},
    this.lenses = HarbouqNumbers.lenses,
    this.lensDay = 0,
    this.told = const {},
  });

  factory HarbouqProgress.fromJson(Map<String, dynamic> j) => HarbouqProgress(
    xp: j['xp'] as int? ?? 0,
    levels: {
      for (final MapEntry(:key, :value) in (j['levels'] as Map<String, dynamic>? ?? {}).entries)
        key: {for (final MapEntry(key: id, :value) in (value as Map<String, dynamic>).entries) id: LevelRecord.fromJson(value as Map<String, dynamic>)},
    },
    lastGame: j['lastGame'] as String?,
    lastLevel: j['lastLevel'] as String?,
    stats: Map<String, int>.from(j['stats'] as Map? ?? const {}),
    earned: Set<String>.from(j['earned'] as List? ?? const []),
    name: j['name'] as String?,
    playerId: j['pid'] as String?,
    dailyDay: j['dDay'] as int? ?? 0,
    dailyStreak: j['dStreak'] as int? ?? 0,
    dailyScore: j['dScore'] as int? ?? 0,
    dailyMarks: j['dMarks'] as String? ?? '',
    dailyStarted: j['dStart'] as int? ?? 0,
    friends: {
      for (final MapEntry(:key, :value) in (j['friends'] as Map<String, dynamic>? ?? {}).entries) key: FriendRecord.fromJson(value as Map<String, dynamic>),
    },
    seenCodes: Set<String>.from(j['seen'] as List? ?? const []),
    // Who was here before there were lenses gets those of the ranks they have.
    lenses: j['lens'] as int? ?? HarbouqNumbers.lenses + _lensesOf(giftsUpTo(_levelAt(j['xp'] as int? ?? 0))),
    lensDay: j['lensDay'] as int? ?? 0,
    told: Set<String>.from(j['told'] as List? ?? const []),
  );

  /// Reads a save from when levels went by their place (see [levelAt]).
  factory HarbouqProgress.fromPlaces(Map<String, dynamic> j) => HarbouqProgress.fromJson({
    ...j,
    'levels': {
      for (final MapEntry(:key, :value) in (j['levels'] as Map<String, dynamic>? ?? {}).entries)
        key: {for (final MapEntry(key: place, :value) in (value as Map<String, dynamic>).entries) levelAt(int.parse(place)): value},
    },
    'lastLevel': switch (j['lastLevel']) {
      final int place => levelAt(place),
      _ => null,
    },
  });

  final int xp;

  /// Game id → level id → best record.
  final Map<String, Map<String, LevelRecord>> levels;
  final String? lastGame;
  final String? lastLevel;

  /// Running counts for achievements and the stats page; see [Stat].
  final Map<String, int> stats;

  /// Ids of the achievements unlocked.
  final Set<String> earned;

  /// The name friends see on challenges; asked for the first time one is sent.
  final String? name;

  /// A random id, so two friends with the same name stay apart.
  final String? playerId;

  /// The last day the daily challenge was played (yyyymmdd), the run of days
  /// in a row, and that day's score and ✅/❌ marks.
  final int dailyDay;
  final int dailyStreak;
  final int dailyScore;
  final String dailyMarks;

  /// The last day the daily challenge was started. Ahead of [dailyDay], the
  /// player left it unfinished: it still counts, so it can't be replayed.
  final int dailyStarted;

  /// Friend id → record.
  final Map<String, FriendRecord> friends;

  /// Challenge codes already played or counted, so one code pays once.
  final Set<String> seenCodes;

  /// العدسات: a hint takes one. [lensDay] is the last day they were filled up.
  final int lenses, lensDay;

  /// The parts of the story that have been told, and the games whose rules
  /// have been shown.
  final Set<String> told;

  Map<String, dynamic> toJson() => {
    'xp': xp,
    'levels': {
      for (final MapEntry(:key, :value) in levels.entries) key: {for (final MapEntry(key: id, :value) in value.entries) id: value.toJson()},
    },
    'lastGame': ?lastGame,
    'lastLevel': ?lastLevel,
    if (stats.isNotEmpty) 'stats': stats,
    if (earned.isNotEmpty) 'earned': [...earned],
    'name': ?name,
    'pid': ?playerId,
    if (dailyDay > 0) ...{'dDay': dailyDay, 'dStreak': dailyStreak, 'dScore': dailyScore, 'dMarks': dailyMarks},
    if (dailyStarted > 0) 'dStart': dailyStarted,
    if (friends.isNotEmpty) 'friends': {for (final MapEntry(:key, :value) in friends.entries) key: value.toJson()},
    if (seenCodes.isNotEmpty) 'seen': [...seenCodes],
    'lens': lenses,
    if (lensDay > 0) 'lensDay': lensDay,
    if (told.isNotEmpty) 'told': [...told],
  };

  HarbouqProgress copyWith({
    int? xp,
    Map<String, Map<String, LevelRecord>>? levels,
    String? lastGame,
    String? lastLevel,
    Map<String, int>? stats,
    Set<String>? earned,
    String? name,
    String? playerId,
    int? dailyDay,
    int? dailyStreak,
    int? dailyScore,
    String? dailyMarks,
    int? dailyStarted,
    Map<String, FriendRecord>? friends,
    Set<String>? seenCodes,
    int? lenses,
    int? lensDay,
    Set<String>? told,
  }) => HarbouqProgress(
    xp: xp ?? this.xp,
    levels: levels ?? this.levels,
    lastGame: lastGame ?? this.lastGame,
    lastLevel: lastLevel ?? this.lastLevel,
    stats: stats ?? this.stats,
    earned: earned ?? this.earned,
    name: name ?? this.name,
    playerId: playerId ?? this.playerId,
    dailyDay: dailyDay ?? this.dailyDay,
    dailyStreak: dailyStreak ?? this.dailyStreak,
    dailyScore: dailyScore ?? this.dailyScore,
    dailyMarks: dailyMarks ?? this.dailyMarks,
    dailyStarted: dailyStarted ?? this.dailyStarted,
    friends: friends ?? this.friends,
    seenCodes: seenCodes ?? this.seenCodes,
    lenses: lenses ?? this.lenses,
    lensDay: lensDay ?? this.lensDay,
    told: told ?? this.told,
  );

  // Player level: level n starts at 50·n·(n−1) XP (0, 100, 300, 600, 1000…).
  static int xpToReach(int level) => HarbouqNumbers.xpStep * level * (level - 1);
  int get playerLevel => _levelAt(xp);

  static int _levelAt(int xp) {
    var n = 1;
    while (xp >= xpToReach(n + 1)) {
      n++;
    }
    return n;
  }

  int get xpIntoLevel => xp - xpToReach(playerLevel);
  int get xpForNextLevel => xpToReach(playerLevel + 1) - xpToReach(playerLevel);

  /// حربوق's name for the player at their level.
  String get title => titleFor(playerLevel);

  int stat(Stat s) => stats[s.name] ?? 0;

  /// How many challenges of [g] were solved, wherever they came up.
  int solvedIn(HarbouqGame g) => stats[_solved(g)] ?? 0;

  static String _solved(HarbouqGame g) => 'solved:${g.id}';

  /// Whether the ranks reached so far make something easier.
  bool has(Perk perk) => giftsUpTo(playerLevel).any((g) => g.perk == perk);

  /// The frames that came with them.
  Set<PortraitFrame> get frames => {for (final g in giftsUpTo(playerLevel)) ?g.frame};

  static int _lensesOf(Iterable<Gift> gifts) => gifts.fold(0, (sum, g) => sum + g.lenses);

  /// On a new [day] there are always some lenses.
  HarbouqProgress onDay(int day) => day <= lensDay ? this : copyWith(lensDay: day, lenses: max(lenses, HarbouqNumbers.lensesADay));

  HarbouqProgress withLensUsed() => copyWith(lenses: max(0, lenses - 1));

  /// Remembers that [id] has been told.
  HarbouqProgress hearing(String id) => told.contains(id) ? this : copyWith(told: {...told, id});

  /// The achievements they have, of those there are today.
  int get achieved => achievements.where((a) => earned.contains(a.id)).length;

  LevelRecord record(HarbouqGame g, String level) => levels[g.id]?[level] ?? const LevelRecord();
  int starsIn(HarbouqGame g) => (levels[g.id] ?? const {}).values.fold(0, (a, r) => a + r.stars);
  int get totalStars => levels.values.expand((m) => m.values).fold(0, (a, r) => a + r.stars);

  /// Levels passed (at least one star), over all games.
  int get levelsPassed => levels.values.expand((m) => m.values).where((r) => r.stars > 0).length;

  /// Levels with all three stars.
  int get perfectLevels => levels.values.expand((m) => m.values).where((r) => r.stars >= 3).length;

  /// Of how many games something has been solved.
  int get gamesPlayed => HarbouqGame.puzzles.where((g) => solvedIn(g) > 0).length;

  /// What an endless run of a game is written down as, among its levels.
  static const endless = 'endless';

  LevelRecord runOf(HarbouqGame g) => record(g, endless);

  /// The first level is always open; each one after needs a star on the one
  /// [before] it. One already passed stays open, whatever comes before it later.
  bool isOpen(HarbouqGame g, String level, {required String? before}) => before == null || record(g, before).stars > 0 || record(g, level).stars > 0;

  /// Counts [result]'s answers into the running stats: right, wrong, fast,
  /// hints, and the run of right answers in a row.
  Map<String, int> _counted(LevelResult result, {Map<Stat, int> extra = const {}}) {
    final s = {...stats};
    void add(Stat k, int n) => s[k.name] = (s[k.name] ?? 0) + n;
    var streak = s[Stat.streak.name] ?? 0;
    var best = s[Stat.bestStreak.name] ?? 0;
    for (final o in result.outcomes) {
      streak = o.correct ? streak + 1 : 0;
      best = max(best, streak);
      if (o.game case final g? when o.correct) s[_solved(g)] = (s[_solved(g)] ?? 0) + 1;
    }
    s[Stat.streak.name] = streak;
    s[Stat.bestStreak.name] = best;
    add(Stat.correct, result.correct);
    add(Stat.wrong, result.wrong);
    add(Stat.fast, result.outcomes.where((o) => o.fast).length);
    add(Stat.hints, result.hints);
    add(Stat.plays, 1);
    add(Stat.ms, result.ms);
    for (final MapEntry(:key, :value) in extra.entries) {
      add(key, value);
    }
    return s;
  }

  /// Unlocks what [next] now meets, adding each one's XP; then checks again,
  /// since that XP can lift the player's level.
  static (HarbouqProgress, List<Achievement>) _unlock(HarbouqProgress next) {
    final got = <Achievement>[];
    var p = next;
    while (true) {
      final fresh = [
        for (final a in achievements)
          if (!p.earned.contains(a.id) && a.isMet(p)) a,
      ];
      if (fresh.isEmpty) return (p, got);
      got.addAll(fresh);
      p = p.copyWith(earned: {...p.earned, for (final a in fresh) a.id}, xp: p.xp + fresh.fold(0, (s, a) => s + a.xp));
    }
  }

  /// Wraps up a change that pays [base] XP, as many times as [remote] says:
  /// unlocks achievements, and reports XP and level-up.
  (HarbouqProgress, LevelReward) _reward(
    HarbouqProgress next, {
    int base = 0,
    Remote remote = const Remote(),
    int newStars = 0,
    bool firstClear = false,
    bool newBest = false,
    int chest = 0,
    int lenses = 0,
    bool treasure = false,
  }) {
    final times = remote.xpTimes;
    final (done, got) = _unlock(next.copyWith(xp: next.xp + base * times));
    final gifts = [
      for (final g in giftsUpTo(done.playerLevel))
        if (g.level > playerLevel) g,
    ];
    final all = lenses + chest + _lensesOf(gifts);
    return (
      done.copyWith(lenses: done.lenses + all),
      LevelReward(
        xp: done.xp - xp,
        newStars: newStars,
        firstClear: firstClear,
        newBest: newBest,
        levelUp: done.playerLevel > playerLevel ? done.playerLevel : null,
        achievements: got,
        times: times,
        lenses: all,
        chest: chest,
        gifts: gifts,
        treasure: treasure,
      ),
    );
  }

  /// XP for the right answers themselves.
  static int _answersXp(LevelResult r, Remote remote) => min(remote[Dial.xpCorrectCap], remote[Dial.xpPerCorrect] * r.correct);

  /// Records [result] and works out the reward. Replaying only pays for real
  /// improvement, so farming an easy level earns little. The first time also
  /// opens the [chest] there, and brings the treasure back at the end of a
  /// chapter ([boss]).
  (HarbouqProgress, LevelReward) finish(HarbouqGame g, String level, LevelResult result, {Remote remote = const Remote(), int chest = 0, bool boss = false}) {
    final old = record(g, level);
    final stars = result.stars;
    final gained = max(0, stars - old.stars);
    final firstClear = old.stars == 0 && stars > 0;
    final updated = LevelRecord(stars: max(old.stars, stars), best: max(old.best, result.score), plays: old.plays + 1);
    final allRight = result.outcomes.isNotEmpty && result.wrong == 0;
    return _reward(
      copyWith(
        levels: {
          ...levels,
          g.id: {...?levels[g.id], level: updated},
        },
        lastGame: g.id,
        lastLevel: level,
        stats: _counted(result, extra: {if (allRight && result.hints == 0) Stat.cleanLevels: 1, if (firstClear && boss) Stat.treasures: 1}),
      ),
      base: _answersXp(result, remote) + remote[Dial.xpPerNewStar] * gained + (firstClear ? remote[Dial.xpFirstClear] : 0),
      remote: remote,
      newStars: gained,
      firstClear: firstClear,
      newBest: result.score > old.best,
      chest: firstClear ? chest : 0,
      treasure: firstClear && boss,
    );
  }

  /// Records a run of [g] without an end: it pays for everything solved.
  (HarbouqProgress, LevelReward) finishRun(HarbouqGame g, LevelResult run, {Remote remote = const Remote()}) {
    final old = runOf(g), solved = run.correct, gained = max(0, run.stars - old.stars);
    final updated = LevelRecord(stars: max(old.stars, run.stars), best: max(old.best, run.score), plays: old.plays + 1, most: max(old.most, solved));
    return _reward(
      copyWith(
        levels: {
          ...levels,
          g.id: {...?levels[g.id], endless: updated},
        },
        stats: _counted(run),
      ),
      base: remote[Dial.xpPerCorrect] * HarbouqNumbers.xpRunTimes * solved + remote[Dial.xpPerNewStar] * gained,
      remote: remote,
      newStars: gained,
      newBest: solved > old.most,
    );
  }

  /// XP for a case of القضية الغامضة, whose stars live in the case files'
  /// own save: same rule as the games, paid only for stars not had before.
  (HarbouqProgress, LevelReward) solveCase({required int oldStars, required int stars, Remote remote = const Remote()}) {
    final gained = max(0, stars - oldStars);
    final firstClear = oldStars == 0 && stars > 0;
    final s = {...stats};
    if (firstClear) s[Stat.cases.name] = (s[Stat.cases.name] ?? 0) + 1;
    return _reward(
      copyWith(stats: s),
      base: (stars > 0 ? remote[Dial.xpPerCorrect] : 0) + remote[Dial.xpPerNewStar] * gained + (firstClear ? remote[Dial.xpFirstClear] : 0),
      remote: remote,
      newStars: gained,
      firstClear: firstClear,
    );
  }

  /// Whether today's daily challenge ([day] as yyyymmdd) is already done.
  bool dailyDoneOn(int day) => dailyDay == day;

  /// Records the daily challenge of [day]. Only the first play of a day
  /// counts; days in a row grow the streak and its bonus.
  (HarbouqProgress, LevelReward) finishDaily(int day, int yesterday, LevelResult result, {Remote remote = const Remote()}) {
    if (dailyDoneOn(day)) return (this, const LevelReward.none());
    final int streak = dailyDay == yesterday ? dailyStreak + 1 : 1;
    final s = _counted(result);
    s[Stat.dailies.name] = (s[Stat.dailies.name] ?? 0) + 1;
    s[Stat.bestDaily.name] = max(s[Stat.bestDaily.name] ?? 0, streak);
    return _reward(
      copyWith(stats: s, dailyDay: day, dailyStreak: streak, dailyScore: result.score, dailyMarks: result.outcomes.map((o) => o.correct ? '✅' : '❌').join()),
      base: remote[Dial.xpDaily] + _answersXp(result, remote) + remote[Dial.xpDailyStreak] * min(streak, HarbouqNumbers.dailyStreakCap),
      remote: remote,
      lenses: HarbouqNumbers.dailyLenses,
    );
  }

  /// Marks the daily challenge of [day] as begun: from here on, leaving it
  /// counts as playing it.
  HarbouqProgress startDaily(int day) => dailyDoneOn(day) ? this : copyWith(dailyStarted: day);

  /// A daily challenge was started and never finished (the app was closed).
  bool get dailyLeftOpen => dailyStarted > dailyDay;

  /// Extra XP the player earned by choice (a rewarded ad doubling a level's).
  (HarbouqProgress, LevelReward) bonus(int gain) => _reward(this, base: max(0, gain));

  /// The player's name and id for challenges, set once.
  HarbouqProgress named(String newName, String newId) => copyWith(name: newName, playerId: playerId ?? newId);

  /// Records a duel with a friend: [mine] against [theirs] on the same level.
  /// Pays a little for playing and more for winning; replaying the same
  /// friend's code is the caller's to prevent.
  (HarbouqProgress, LevelReward) duel({
    required String code,
    required String friendId,
    required String friendName,
    required int mine,
    required int theirs,
    Remote remote = const Remote(),
  }) {
    if (seenCodes.contains(code)) return (this, const LevelReward.none());
    // Keep the last 200 codes: enough to stop replays, small enough to save.
    final seen = [...seenCodes, code];
    final old = friends[friendId] ?? FriendRecord(name: friendName);
    final won = mine > theirs, lost = mine < theirs;
    final updated = FriendRecord(
      name: friendName,
      wins: old.wins + (won ? 1 : 0),
      losses: old.losses + (lost ? 1 : 0),
      draws: old.draws + (!won && !lost ? 1 : 0),
      lastScore: theirs,
    );
    final s = {...stats};
    s[Stat.duels.name] = (s[Stat.duels.name] ?? 0) + 1;
    if (won) s[Stat.duelWins.name] = (s[Stat.duelWins.name] ?? 0) + 1;
    return _reward(
      copyWith(stats: s, friends: {...friends, friendId: updated}, seenCodes: {...seen.skip(max(0, seen.length - 200))}),
      base: remote[Dial.xpDuel] + (won ? remote[Dial.xpDuelWin] : 0),
      remote: remote,
    );
  }

  /// Counts cases solved before cases paid into عالم حربوق, from the case
  /// files' own save. Never lowers the count; unlocks what it now meets.
  (HarbouqProgress, LevelReward) withCasesSolved(int solved) {
    if (solved <= stat(Stat.cases)) return (this, const LevelReward.none());
    return _reward(copyWith(stats: {...stats, Stat.cases.name: solved}));
  }

  /// Adds a friend from a code without a duel yet (the player sent theirs).
  HarbouqProgress befriend(String friendId, String friendName) => friends.containsKey(friendId)
      ? this
      : copyWith(
          friends: {
            ...friends,
            friendId: FriendRecord(name: friendName),
          },
        );
}

/// The running counts kept in [HarbouqProgress.stats].
enum Stat { correct, wrong, fast, hints, plays, ms, streak, bestStreak, cleanLevels, treasures, cases, dailies, bestDaily, duels, duelWins }

/// Keeps [HarbouqProgress] on the phone.
class HarbouqStore {
  /// [remote] says what is paid at the moment something is earned.
  HarbouqStore(Saves saves, {this._remote = _asBuilt})
    : _slot = SaveSlot(
        saves,
        Save.harbouq,
        parse: HarbouqProgress.fromJson,
        toJson: (p) => p.toJson(),
        before: const {Save.harbouqByPlace: HarbouqProgress.fromPlaces},
      );

  /// For tests: nothing is written anywhere.
  HarbouqStore.memory() : this(const Saves.nowhere());

  static Future<HarbouqStore> load({Remote Function() remote = _asBuilt}) async => HarbouqStore(await Saves.open(), remote: remote);

  static Remote _asBuilt() => const Remote();

  final Remote Function() _remote;
  final SaveSlot<HarbouqProgress> _slot;
  HarbouqProgress? _cache;

  HarbouqProgress get progress {
    if (_cache != null) return _cache!;
    final saved = _slot.read();
    if (saved == null) return _cache = const HarbouqProgress();
    // Saves from before achievements existed: unlock what was already met.
    final (caughtUp, got) = HarbouqProgress._unlock(saved);
    if (got.isNotEmpty) _slot.write(caughtUp);
    return _cache = caughtUp;
  }

  Future<LevelReward> finish(HarbouqGame g, String level, LevelResult result, {int chest = 0, bool boss = false}) =>
      _save(progress.finish(g, level, result, remote: _remote(), chest: chest, boss: boss));

  Future<LevelReward> finishRun(HarbouqGame g, LevelResult run) => _save(progress.finishRun(g, run, remote: _remote()));

  Future<LevelReward> solveCase({required int oldStars, required int stars}) => _save(progress.solveCase(oldStars: oldStars, stars: stars, remote: _remote()));

  Future<LevelReward> finishDaily(int day, int yesterday, LevelResult result) => _save(progress.finishDaily(day, yesterday, result, remote: _remote()));

  Future<LevelReward> bonus(int gain) => _save(progress.bonus(gain));

  Future<void> startDaily(int day) => update((p) => p.startDaily(day));

  Future<LevelReward> duel({required String code, required String friendId, required String friendName, required int mine, required int theirs}) =>
      _save(progress.duel(code: code, friendId: friendId, friendName: friendName, mine: mine, theirs: theirs, remote: _remote()));

  Future<LevelReward> syncCases(int solved) => _save(progress.withCasesSolved(solved));

  Future<void> update(HarbouqProgress Function(HarbouqProgress) change) async {
    _cache = change(progress);
    await _slot.write(_cache!);
  }

  Future<LevelReward> _save((HarbouqProgress, LevelReward) r) async {
    final (next, reward) = r;
    _cache = next;
    await _slot.write(next);
    return reward;
  }
}

final harbouqStoreProvider = FutureProvider<HarbouqStore>((ref) {
  // A screen may still hold a store after this has moved on to the next one.
  final box = ref.container;
  return HarbouqStore.load(remote: () => box.read(remoteProvider));
});
