import 'package:flutter/foundation.dart';

import '../core/numbers.dart';
import 'content_file.dart';

/// Anything dealt from a deck: it belongs to a pack (by its id) and may be
/// family-safe.
abstract class ContentItem {
  String get id;
  String get pack;
  bool get familySafe;
}

/// One multiple-choice trivia item (fields follow GAME_DESIGN.md §7).
@immutable
class TriviaItem implements ContentItem {
  const TriviaItem({
    required this.id,
    required this.category,
    required this.text,
    required this.answer,
    required this.wrong,
    required this.familySafe,
    required this.pack,
    this.source,
    this.level = 2,
    this.fact,
    this.audio,
  });

  factory TriviaItem.fromJson(Map<String, dynamic> j, String pack) {
    final answer = j.text('answer');
    final wrong = j.texts('wrong');
    must(wrong.length == PartyNumbers.triviaOptions - 1, '${wrong.length} wrong answers');
    must(!wrong.contains(answer), 'the answer is among the wrong ones');
    return TriviaItem(
      id: j.text('id'),
      category: j.text('category'),
      text: j.text('text'),
      answer: answer,
      wrong: wrong,
      familySafe: j['family'] as bool? ?? false,
      pack: pack,
      source: j['source'] as String?,
      level: j['level'] as int? ?? 2,
      fact: j['fact'] as String?,
    );
  }

  @override
  final String id;
  final String category;
  final String text;
  final String answer;
  final List<String> wrong;
  @override
  final bool familySafe;
  @override
  final String pack;
  final String? source;

  /// 1 easy, 2 medium, 3 hard.
  final int level;

  /// A short «تعرف؟» line shown once the answer is out.
  final String? fact;

  /// A clip to play instead of reading the question (تحدي اللهجات), under assets/.
  final String? audio;

  /// Quran, prophets, seerah: سلّوم never jokes about these.
  bool get religious => category == 'deen';

  String get categoryLabel => switch (category) {
    'deen' => '📖 دين',
    'geo' => '🗺️ جغرافيا',
    'food' => '🍽️ أكل',
    'football' => '⚽ كورة',
    'heritage' => '🏛️ تراث',
    'science' => '🔬 علوم',
    'animals' => '🐾 حيوانات',
    'dialect' => '🗣️ لهجات',
    _ => '💡 معلومات عامة',
  };
}

/// A "مين فينا أكثر واحد…؟" question.
@immutable
class WhoItem implements ContentItem {
  const WhoItem({required this.id, required this.text, required this.familySafe, required this.pack});

  factory WhoItem.fromJson(Map<String, dynamic> j, String pack) =>
      WhoItem(id: j.text('id'), text: j.text('text'), familySafe: j['family'] as bool? ?? false, pack: pack);

  @override
  final String id;
  final String text;
  @override
  final bool familySafe;
  @override
  final String pack;
}

/// A word for مثّلها.
@immutable
class ActWord implements ContentItem {
  const ActWord({required this.id, required this.category, required this.text, required this.familySafe, required this.pack});

  factory ActWord.fromJson(Map<String, dynamic> j, String pack) =>
      ActWord(id: j.text('id'), category: j.text('category'), text: j.text('text'), familySafe: j['family'] as bool? ?? false, pack: pack);

  @override
  final String id;
  final String category;
  final String text;
  @override
  final bool familySafe;
  @override
  final String pack;

  String get categoryLabel => switch (category) {
    'food' => '🍽️ أكل',
    'places' => '📍 مكان',
    'activities' => '🏕️ طلعة',
    'things' => '🧺 شي',
    'jobs' => '👷 مهنة',
    'sports' => '⚽ رياضة',
    'animals' => '🐾 حيوان',
    _ => '✨ من الحياة',
  };
}

/// A proverb split in two: سلّوم reads [start], the majlis shouts [end].
@immutable
class ProverbItem implements ContentItem {
  const ProverbItem({
    required this.id,
    required this.region,
    required this.start,
    required this.end,
    required this.meaning,
    required this.familySafe,
    required this.pack,
  });

  factory ProverbItem.fromJson(Map<String, dynamic> j, String pack) => ProverbItem(
    id: j.text('id'),
    region: j.text('region'),
    start: j.text('start'),
    end: j.text('end'),
    meaning: j.text('meaning'),
    familySafe: j['family'] as bool? ?? false,
    pack: pack,
  );

  @override
  final String id;
  final String region;
  final String start;
  final String end;
  final String meaning;
  @override
  final bool familySafe;
  @override
  final String pack;

  String get regionLabel => switch (region) {
    'gulf' => '🏜️ مثل خليجي',
    'levant' => '🌿 مثل شامي',
    _ => '📜 مثل عربي',
  };
}

/// A light dare for عجلة الحكم.
@immutable
class DareItem implements ContentItem {
  const DareItem({required this.id, required this.emoji, required this.text, required this.familySafe, required this.pack});

  factory DareItem.fromJson(Map<String, dynamic> j, String pack) =>
      DareItem(id: j.text('id'), emoji: j.text('emoji'), text: j.text('text'), familySafe: j['family'] as bool? ?? false, pack: pack);

  @override
  final String id;
  final String emoji;
  final String text;
  @override
  final bool familySafe;
  @override
  final String pack;
}
