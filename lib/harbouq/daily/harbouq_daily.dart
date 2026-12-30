import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../game/titles.dart' show daysInARow;
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/scoring.dart';
import '../games/mix.dart';
import '../harbouq_game.dart';
import '../make/mixer.dart';

/// A day as yyyymmdd, the key of the daily challenge.
int dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

int today() => dayKey(DateTime.now());

int yesterdayOf(int day) {
  final d = DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100).subtract(const Duration(days: 1));
  return dayKey(d);
}

/// Makes the challenge of [day]: one challenge of each game, harder and harder,
/// and the same ones on every phone, as nothing but the date decides. So to
/// change the makers or the written challenges is to change the days to come.
///
/// Where [remote] switched a game off, the sixth one takes its place, and the
/// challenges of the others stay the same.
HarbouqLevel buildDaily(int day, Pools pools, {Remote remote = const Remote()}) {
  final nth = DateTime.utc(day ~/ 10000, day ~/ 100 % 100, day % 100).difference(DateTime.utc(2026)).inDays;
  const cipher = HarbouqGame.cipher, threads = HarbouqGame.threads;
  final games = [
    HarbouqGame.eagleEye,
    HarbouqGame.witness,
    HarbouqGame.liar,
    HarbouqGame.safe,
    if (nth.isEven) ...[cipher, threads] else ...[threads, cipher],
  ];
  final items = <MixItem>[];
  for (final (i, g) in games.indexed) {
    if (items.length == HarbouqNumbers.dailyQuestions) break;
    if (!remote.isOn(g)) continue;
    final mixer = Mixer(Random(day * 10 + i), pools);
    items.add(mixer.make(g, 3 + i ~/ 2, id: '$day-$i', turn: g == cipher ? nth ~/ 2 : nth));
  }
  return HarbouqLevel(id: 'daily', title: 'تحدي اليوم', items: items, hintBudget: HarbouqNumbers.dailyHints);
}

/// The challenge of a day, put together when it is opened: what is switched off
/// after that doesn't change it.
final harbouqDailyProvider = FutureProvider.autoDispose.family<HarbouqLevel, int>(
  (ref, day) async => buildDaily(day, await ref.watch(poolsProvider.future), remote: ref.read(remoteProvider)),
);

/// The text shared after the daily challenge: the marks, not the answers.
String dailyShareText({required int day, required String marks, required int score, required int streak}) {
  final d = '${day % 100}/${day ~/ 100 % 100}';
  return [
    '🕵️ تحدي حربوق اليومي • $d',
    marks,
    '🏆 $score نقطة${streak > 1 ? ' • 🔥 ${daysInARow(streak)}' : ''}',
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
  await store.finishDaily(day, yesterdayOf(day), LevelResult.cutShort(const [], HarbouqNumbers.dailyQuestions));
  return true;
}
