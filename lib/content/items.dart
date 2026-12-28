import 'package:flutter/foundation.dart';

import '../core/numbers.dart';
import 'content_file.dart';

/// Anything dealt from a deck: it belongs to a pack, by its id.
abstract class ContentItem {
  String get id;
  String get pack;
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
    required this.pack,
    this.source,
    this.level = 2,
    this.fact,
    this.audio,
  });

  factory TriviaItem.fromJson(Map<String, dynamic> j, String pack) {
    final answer = j.text('answer');
    final wrong = j.texts('wrong');
    must(wrong.length == PartyNumbers.triviaOptions - 1, '${wrong.length} أجوبة غلط، والمطلوب ${PartyNumbers.triviaOptions - 1}');
    must(!wrong.contains(answer), 'الجواب الصح مكتوب كمان مع الأجوبة الغلط');
    return TriviaItem(
      id: j.text('id'),
      category: j.text('category'),
      text: j.text('text'),
      answer: answer,
      wrong: wrong,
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

  /// How each category is shown.
  static const categories = {
    'deen': '📖 دين',
    'geo': '🗺️ جغرافيا',
    'food': '🍽️ أكل',
    'football': '⚽ كورة',
    'heritage': '🏛️ تراث',
    'science': '🔬 علوم',
    'animals': '🐾 حيوانات',
    'dialect': '🗣️ لهجات',
    'general': '💡 معلومات عامة',
  };
  String get categoryLabel => categories[category] ?? categories['general']!;
}

/// A "مين فينا أكثر واحد…؟" question.
@immutable
class WhoItem implements ContentItem {
  const WhoItem({required this.id, required this.text, required this.pack});

  factory WhoItem.fromJson(Map<String, dynamic> j, String pack) => WhoItem(id: j.text('id'), text: j.text('text'), pack: pack);

  @override
  final String id;
  final String text;
  @override
  final String pack;
}

/// A word for مثّلها.
@immutable
class ActWord implements ContentItem {
  const ActWord({required this.id, required this.category, required this.text, required this.pack});

  factory ActWord.fromJson(Map<String, dynamic> j, String pack) => ActWord(id: j.text('id'), category: j.text('category'), text: j.text('text'), pack: pack);

  @override
  final String id;
  final String category;
  final String text;
  @override
  final String pack;

  /// How each category is shown.
  static const categories = {
    'food': '🍽️ أكل',
    'places': '📍 مكان',
    'activities': '🏕️ طلعة',
    'things': '🧺 شي',
    'jobs': '👷 مهنة',
    'sports': '⚽ رياضة',
    'animals': '🐾 حيوان',
    'life': '✨ من الحياة',
  };
  String get categoryLabel => categories[category] ?? categories['life']!;
}

/// A proverb split in two: سلّوم reads [start], the majlis shouts [end].
@immutable
class ProverbItem implements ContentItem {
  const ProverbItem({required this.id, required this.region, required this.start, required this.end, required this.meaning, required this.pack});

  factory ProverbItem.fromJson(Map<String, dynamic> j, String pack) =>
      ProverbItem(id: j.text('id'), region: j.text('region'), start: j.text('start'), end: j.text('end'), meaning: j.text('meaning'), pack: pack);

  @override
  final String id;
  final String region;
  final String start;
  final String end;
  final String meaning;
  @override
  final String pack;

  /// How each region is shown.
  static const regions = {'gulf': '🏜️ مثل خليجي', 'levant': '🌿 مثل شامي', 'common': '📜 مثل عربي'};
  String get regionLabel => regions[region] ?? regions['common']!;
}

/// A light dare for عجلة الحكم.
@immutable
class DareItem implements ContentItem {
  const DareItem({required this.id, required this.emoji, required this.text, required this.pack, this.kind});

  factory DareItem.fromJson(Map<String, dynamic> j, String pack) =>
      DareItem(id: j.text('id'), emoji: j.text('emoji'), kind: j['kind'] is String ? j['kind'] as String : null, text: j.text('text'), pack: pack);

  @override
  final String id;
  final String emoji;

  /// What it is about, one of [kinds]: that is its picture on the wheel. One
  /// without a kind the game knows is played all the same, with its [emoji].
  final String? kind;
  final String text;
  @override
  final String pack;

  /// How each kind is called.
  static const kinds = {
    'sing': '🎤 غناء',
    'mimic': '🦜 تقليد',
    'present': '📺 تقديم',
    'act': '🎬 تمثيل',
    'move': '👟 حركة',
    'hush': '🤐 سكوت',
    'race': '⏱️ سرعة',
    'phone': '📱 جوال',
    'serve': '☕ ضيافة',
    'praise': '💐 كلام حلو',
    'tell': '📖 سوالف',
    'pardon': '🗝️ عفو',
  };
}
