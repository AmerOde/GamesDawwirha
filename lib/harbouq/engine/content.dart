import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../harbouq_game.dart';

/// One level of a game as written in `assets/content/harbouq/<game>.json`.
/// Each game parses its own [items]; this layer only knows levels and time.
@immutable
class HarbouqLevel {
  const HarbouqLevel({required this.title, required this.seconds, required this.items, this.lives = 0, this.hintBudget});

  factory HarbouqLevel.fromJson(Map<String, dynamic> j) => HarbouqLevel(
    title: j['title'] as String,
    seconds: j['seconds'] as int? ?? 0,
    items: (j['items'] as List).cast<Map<String, dynamic>>(),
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

/// Reads a game's levels from its JSON file.
Future<List<HarbouqLevel>> loadHarbouqLevels(AssetBundle bundle, HarbouqGame game) async {
  final raw = jsonDecode(await bundle.loadString('assets/content/harbouq/${game.id}.json', cache: false)) as Map<String, dynamic>;
  return [for (final l in (raw['levels'] as List).cast<Map<String, dynamic>>()) HarbouqLevel.fromJson(l)];
}

final harbouqLevelsProvider = FutureProvider.family<List<HarbouqLevel>, HarbouqGame>((ref, game) => loadHarbouqLevels(rootBundle, game));
