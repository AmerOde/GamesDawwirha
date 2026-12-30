import 'package:flutter/services.dart';

import '../../cases/case_file.dart';
import '../../daily/daily_puzzle.dart';
import '../../harbouq/engine/content.dart';
import '../../harbouq/road/road.dart';
import '../question_bank.dart';

/// Reads all of the content in [files], the way the game is going to. Fails
/// when something is missing that the game can't do without.
Future<void> rehearse(AssetBundle files) async {
  await QuestionBank.loadBundled(files);
  await loadDailyPuzzles(files);
  await loadCases(files);
  await Pools.load(files);
  await Road.load(files);
}
