import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/scoring.dart';
import '../harbouq_game.dart';

/// A day as yyyymmdd, the key of the daily challenge.
int dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

int today() => dayKey(DateTime.now());

int yesterdayOf(int day) {
  final d = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100).subtract(const Duration(days: 1));
  return dayKey(d);
}

/// The games the daily challenge draws from, and from which of their levels
/// (the harder ones need more time than a daily question gets). To change this,
/// or what is in these levels, is to change the days to come: phones with
/// another version of the game get other questions.
const dailyGames = {
  HarbouqGame.liar: ['lv1', 'lv2'],
  HarbouqGame.trick: ['lv1', 'lv2'],
  HarbouqGame.missing: ['lv1', 'lv2'],
  HarbouqGame.connect: ['lv1', 'lv2'],
  HarbouqGame.eagleEye: ['lv1'],
  HarbouqGame.memory: ['lv1'],
};

/// Builds the challenge of [day] from every game's content: five games, one
/// challenge each, chosen by the date so every phone gets the same five.
/// Each item is tagged with its game, as تحدي الداهية reads them.
HarbouqLevel buildDaily(int day, Map<HarbouqGame, List<HarbouqLevel>> content) {
  final rnd = Random(day);
  final games = [...dailyGames.keys]..shuffle(rnd);
  final items = <Map<String, dynamic>>[];
  for (final g in games.take(HarbouqNumbers.dailyQuestions)) {
    final pool = [for (final id in dailyGames[g]!) ...?content[g]?.byId(id)?.items];
    if (pool.isEmpty) continue;
    items.add({...pool[rnd.nextInt(pool.length)], 'type': g.id});
  }
  return HarbouqLevel(id: 'daily', title: 'تحدي اليوم', seconds: HarbouqNumbers.dailySeconds, items: items, hintBudget: HarbouqNumbers.dailyHints);
}

final harbouqDailyProvider = FutureProvider.family<HarbouqLevel, int>((ref, day) async {
  final content = {for (final g in dailyGames.keys) g: await loadHarbouqLevels(rootBundle, g)};
  return buildDaily(day, content);
});

/// The text shared after the daily challenge: the marks, not the answers.
String dailyShareText({required int day, required String marks, required int score, required int streak}) {
  final d = '${day % 100}/${day ~/ 100 % 100}';
  return [
    '🕵️ تحدي حربوق اليومي • $d',
    marks,
    '🏆 $score نقطة${streak > 1 ? ' • 🔥 $streak أيام ورا بعض' : ''}',
    'تقدر تغلبني؟ العبها في دوّرها ← عالم حربوق',
  ].join('\n');
}

/// A daily challenge started and never finished (the app was closed half
/// way) counts as played with nothing answered, so it can't be replayed to
/// see the questions first. Returns whether anything changed.
Future<bool> settleOpenDaily(HarbouqStore store) async {
  final p = store.progress;
  if (!p.dailyLeftOpen) return false;
  final day = p.dailyStarted;
  await store.finishDaily(day, yesterdayOf(day), LevelResult.cutShort(const [], HarbouqNumbers.dailyQuestions, HarbouqNumbers.dailySeconds * 1000));
  return true;
}
