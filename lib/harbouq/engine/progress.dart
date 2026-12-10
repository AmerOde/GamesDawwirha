import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../harbouq_game.dart';
import 'scoring.dart';

/// Best result on one level.
@immutable
class LevelRecord {
  const LevelRecord({this.stars = 0, this.best = 0, this.plays = 0});

  factory LevelRecord.fromJson(Map<String, dynamic> j) =>
      LevelRecord(stars: j['s'] as int? ?? 0, best: j['b'] as int? ?? 0, plays: j['p'] as int? ?? 0);

  final int stars;
  final int best;
  final int plays;

  Map<String, dynamic> toJson() => {'s': stars, 'b': best, 'p': plays};
}

/// What a finished level earned.
@immutable
class LevelReward {
  const LevelReward({required this.xp, required this.newStars, required this.firstClear, required this.newBest, required this.levelUp});
  final int xp;
  final int newStars;
  final bool firstClear;
  final bool newBest;

  /// The player's level after this reward, if it went up; null otherwise.
  final int? levelUp;
}

/// Everything حربوق's world remembers, kept on the phone.
@immutable
class HarbouqProgress {
  const HarbouqProgress({this.xp = 0, this.levels = const {}, this.lastGame, this.lastLevel});

  factory HarbouqProgress.fromJson(Map<String, dynamic> j) => HarbouqProgress(
    xp: j['xp'] as int? ?? 0,
    levels: {
      for (final MapEntry(:key, :value) in (j['levels'] as Map<String, dynamic>? ?? {}).entries)
        key: {
          for (final MapEntry(key: k, :value) in (value as Map<String, dynamic>).entries)
            int.parse(k): LevelRecord.fromJson(value as Map<String, dynamic>),
        },
    },
    lastGame: j['lastGame'] as String?,
    lastLevel: j['lastLevel'] as int?,
  );

  final int xp;

  /// Game id → level index → best record.
  final Map<String, Map<int, LevelRecord>> levels;
  final String? lastGame;
  final int? lastLevel;

  Map<String, dynamic> toJson() => {
    'xp': xp,
    'levels': {
      for (final MapEntry(:key, :value) in levels.entries)
        key: {for (final MapEntry(key: k, :value) in value.entries) '$k': value.toJson()},
    },
    'lastGame': ?lastGame,
    'lastLevel': ?lastLevel,
  };

  // Player level: level n starts at 50·n·(n−1) XP (0, 100, 300, 600, 1000…).
  static int xpToReach(int level) => 50 * level * (level - 1);
  int get playerLevel {
    var n = 1;
    while (xp >= xpToReach(n + 1)) {
      n++;
    }
    return n;
  }

  int get xpIntoLevel => xp - xpToReach(playerLevel);
  int get xpForNextLevel => xpToReach(playerLevel + 1) - xpToReach(playerLevel);

  LevelRecord record(HarbouqGame g, int level) => levels[g.id]?[level] ?? const LevelRecord();
  int starsIn(HarbouqGame g) => (levels[g.id] ?? const {}).values.fold(0, (a, r) => a + r.stars);
  int get totalStars => levels.values.expand((m) => m.values).fold(0, (a, r) => a + r.stars);

  /// The first level is always open; each one after needs a star on the one before.
  bool isOpen(HarbouqGame g, int level) => level == 0 || record(g, level - 1).stars > 0;

  /// Records [result] and works out the reward. Replaying only pays for real
  /// improvement, so farming an easy level earns little.
  (HarbouqProgress, LevelReward) finish(HarbouqGame g, int level, LevelResult result) {
    final old = record(g, level);
    final stars = result.stars;
    final gained = max(0, stars - old.stars);
    final firstClear = old.stars == 0 && stars > 0;
    final xpGain = min(20, 2 * result.correct) + 15 * gained + (firstClear ? 25 : 0);
    final updated = LevelRecord(stars: max(old.stars, stars), best: max(old.best, result.score), plays: old.plays + 1);
    final next = HarbouqProgress(
      xp: xp + xpGain,
      levels: {
        ...levels,
        g.id: {...?levels[g.id], level: updated},
      },
      lastGame: g.id,
      lastLevel: level,
    );
    return (
      next,
      LevelReward(
        xp: xpGain,
        newStars: gained,
        firstClear: firstClear,
        newBest: result.score > old.best,
        levelUp: next.playerLevel > playerLevel ? next.playerLevel : null,
      ),
    );
  }
}

/// XP for a case of القضية الغامضة, whose stars live in the case files'
/// own save: same rule as the games, paid only for stars not had before.
extension CaseXp on HarbouqProgress {
  (HarbouqProgress, LevelReward) solveCase({required int oldStars, required int stars}) {
    final gained = max(0, stars - oldStars);
    final firstClear = oldStars == 0 && stars > 0;
    final xpGain = (stars > 0 ? 2 : 0) + 15 * gained + (firstClear ? 25 : 0);
    final next = HarbouqProgress(xp: xp + xpGain, levels: levels, lastGame: lastGame, lastLevel: lastLevel);
    return (
      next,
      LevelReward(
        xp: xpGain,
        newStars: gained,
        firstClear: firstClear,
        newBest: false,
        levelUp: next.playerLevel > playerLevel ? next.playerLevel : null,
      ),
    );
  }
}

/// Saves [HarbouqProgress] in shared preferences.
class HarbouqStore {
  HarbouqStore(this._prefs);
  final SharedPreferences? _prefs;
  static const _key = 'harbouq_v1';

  static Future<HarbouqStore> load() async => HarbouqStore(await SharedPreferences.getInstance());

  /// For tests: nothing is written anywhere.
  HarbouqStore.memory() : _prefs = null;

  HarbouqProgress? _cache;

  HarbouqProgress get progress {
    if (_cache != null) return _cache!;
    final raw = _prefs?.getString(_key);
    if (raw == null) return _cache = const HarbouqProgress();
    try {
      return _cache = HarbouqProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // A broken save must never lock the player out.
      return _cache = const HarbouqProgress();
    }
  }

  Future<LevelReward> finish(HarbouqGame g, int level, LevelResult result) => _save(progress.finish(g, level, result));

  Future<LevelReward> solveCase({required int oldStars, required int stars}) => _save(progress.solveCase(oldStars: oldStars, stars: stars));

  Future<LevelReward> _save((HarbouqProgress, LevelReward) r) async {
    final (next, reward) = r;
    _cache = next;
    await _prefs?.setString(_key, jsonEncode(next.toJson()));
    return reward;
  }
}

final harbouqStoreProvider = FutureProvider<HarbouqStore>((ref) => HarbouqStore.load());
