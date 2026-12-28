import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/release/content_control.dart';
import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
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
///
/// Another game takes the place of one that [remote] switched off, and the
/// questions of the others stay the same.
HarbouqLevel buildDaily(int day, Map<HarbouqGame, List<HarbouqLevel>> content, {Remote remote = const Remote()}) {
  final rnd = Random(day);
  final games = [...dailyGames.keys]..shuffle(rnd);
  final items = <Map<String, dynamic>>[];
  for (final g in games) {
    if (items.length == HarbouqNumbers.dailyQuestions) break;
    final pool = [for (final id in dailyGames[g]!) ...?content[g]?.byId(id)?.items];
    if (pool.isEmpty) continue;
    final item = pool[rnd.nextInt(pool.length)];
    if (remote.isOn(g)) items.add({...item, 'type': g.id});
  }
  return HarbouqLevel(id: 'daily', title: 'تحدي اليوم', seconds: HarbouqNumbers.dailySeconds, items: items, hintBudget: HarbouqNumbers.dailyHints);
}

/// The challenge of [day], with the files of all its games read at once.
Future<HarbouqLevel> loadDaily(AssetBundle files, int day, {Remote remote = const Remote()}) async {
  final levels = await Future.wait(dailyGames.keys.map((g) => loadHarbouqLevels(files, g)));
  return buildDaily(day, Map.fromIterables(dailyGames.keys, levels), remote: remote);
}

/// The challenge of a day, put together when it is opened: what is switched off
/// after that doesn't change it.
final harbouqDailyProvider = FutureProvider.autoDispose.family<HarbouqLevel, int>(
  (ref, day) => loadDaily(ref.read(contentProvider), day, remote: ref.read(remoteProvider)),
);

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
