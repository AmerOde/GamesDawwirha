import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/content_file.dart';
import '../../content/release/content_control.dart';
import '../games/registry.dart';
import '../harbouq_game.dart';

/// One level of a game as written in `assets/content/harbouq/<game>.json`.
/// Each game parses its own [items]; this layer only knows levels and time.
@immutable
class HarbouqLevel {
  const HarbouqLevel({required this.id, this.number = 0, required this.title, required this.seconds, required this.items, this.lives = 0, this.hintBudget});

  factory HarbouqLevel.fromJson(Map<String, dynamic> j) => HarbouqLevel(
    id: j.text('id'),
    title: j.text('title'),
    seconds: j['seconds'] as int? ?? 0,
    items: j.objects('items'),
    lives: j['lives'] as int? ?? 0,
    hintBudget: j['hintBudget'] as int?,
  );

  /// What saves and challenge codes know it by: unlike its place in the file,
  /// it never changes. Every game has its own.
  final String id;

  /// Its place among the levels that can be played, from 1.
  final int number;
  final String title;

  /// Time for each challenge in seconds; 0 means untimed.
  final int seconds;
  final List<Map<String, dynamic>> items;

  /// Wrong answers allowed before the level ends; 0 means no limit.
  final int lives;

  /// Hints for the whole level; null means each challenge's own hints.
  final int? hintBudget;
}

/// Reads a game's levels from its JSON file. A challenge the game can't read is
/// left out of its level, and a level with none left is left out as well.
Future<List<HarbouqLevel>> loadHarbouqLevels(AssetBundle bundle, HarbouqGame game) async {
  final file = await ContentFile.read(bundle, 'harbouq/${game.id}.json');
  final spec = gameSpecs[game]!;
  final ids = <String>{};
  var number = 0;
  final levels = file.list('levels', (j) {
    final level = HarbouqLevel.fromJson(j);
    must(ids.add(level.id), 'في مرحلتين اسمهم "${level.id}"');
    final good = ContentFile.readEach(level.items, (item) {
      spec.parse(item);
      return item;
    }, where: '${file.name} ${level.id} item').nonNulls.toList();
    must(good.isNotEmpty, 'ولا تحدي بهالمرحلة بينلعب');
    return HarbouqLevel(
      id: level.id,
      number: ++number,
      title: level.title,
      seconds: level.seconds,
      items: good,
      lives: level.lives,
      hintBudget: level.hintBudget,
    );
  });
  must(levels.isNotEmpty, 'ولا مرحلة فيهم بتنلعب');
  return levels;
}

extension HarbouqLevels on List<HarbouqLevel> {
  /// The level [id], or null when this version of the game doesn't have it.
  HarbouqLevel? byId(String id) {
    for (final l in this) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// The one after the level [id], or null after the last.
  HarbouqLevel? after(String id) {
    final next = indexWhere((l) => l.id == id) + 1;
    return next > 0 && next < length ? this[next] : null;
  }
}

final harbouqLevelsProvider = FutureProvider.family<List<HarbouqLevel>, HarbouqGame>((ref, game) => loadHarbouqLevels(ref.watch(contentProvider), game));
