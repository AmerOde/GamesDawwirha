import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/content_file.dart';
import '../games/registry.dart';
import '../harbouq_game.dart';

/// One level of a game as written in `assets/content/harbouq/<game>.json`.
/// Each game parses its own [items]; this layer only knows levels and time.
@immutable
class HarbouqLevel {
  const HarbouqLevel({required this.title, required this.seconds, required this.items, this.lives = 0, this.hintBudget});

  factory HarbouqLevel.fromJson(Map<String, dynamic> j) => HarbouqLevel(
    title: j.text('title'),
    seconds: j['seconds'] as int? ?? 0,
    items: j.objects('items'),
    lives: j['lives'] as int? ?? 0,
    hintBudget: j['hintBudget'] as int?,
  );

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
  final levels = file.list('levels', (j) {
    final level = HarbouqLevel.fromJson(j);
    final good = ContentFile.readEach(level.items, (item) {
      spec.parse(item);
      return item;
    }, where: '${file.name} «${level.title}» item').nonNulls.toList();
    must(good.isNotEmpty, 'nothing in it can be played');
    return HarbouqLevel(title: level.title, seconds: level.seconds, items: good, lives: level.lives, hintBudget: level.hintBudget);
  });
  must(levels.isNotEmpty, 'no level can be played');
  return levels;
}

final harbouqLevelsProvider = FutureProvider.family<List<HarbouqLevel>, HarbouqGame>((ref, game) => loadHarbouqLevels(rootBundle, game));
