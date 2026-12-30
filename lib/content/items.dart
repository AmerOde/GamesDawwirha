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
      fact: j['fact'] == null ? null : ourDigits(j['fact'] as String),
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

/// A "مين فينا؟" question.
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

  /// How each region is shown. The packs have sayings of their own: what
  /// everybody has heard from a mother, a commentator or a phone goes for a
  /// proverb with سلّوم.
  static const regions = {
    'gulf': '🏜️ مثل خليجي',
    'levant': '🌿 مثل شامي',
    'common': '📜 مثل عربي',
    'ramadan': '🌙 أمثال رمضان',
    'mothers': '🍲 كلام الأمهات',
    'phones': '📱 كلام الجوالات',
    'pitch': '⚽ كلام الملاعب',
    'jordan': '☕ كلام أردني',
  };
  String get regionLabel => regions[region] ?? regions['common']!;
}

/// «وش قصدي؟»: a word سلّوم talks around, among [others] that it could be just
/// as well while he has said little.
@immutable
class RiddleItem implements ContentItem {
  const RiddleItem({required this.id, required this.text, required this.others, required this.clues, required this.pack});

  factory RiddleItem.fromJson(Map<String, dynamic> j, String pack) {
    final text = j.text('text'), others = j.texts('others'), clues = j.texts('clues');
    must(others.length == wordsOnBoard - 1, '${others.length} كلمات ثانية، والمطلوب ${wordsOnBoard - 1}');
    must({text, ...others}.length == wordsOnBoard, 'في كلمة مكتوبة مرتين');
    must(clues.length == cluesEach, '${clues.length} تلميحات، والمطلوب $cluesEach');
    return RiddleItem(id: j.text('id'), text: text, others: others, clues: clues, pack: pack);
  }

  static const wordsOnBoard = 6, cluesEach = 4;

  @override
  final String id;
  final String text;
  final List<String> others;

  /// What he says about it, one after the other: the first could be about any
  /// of them, the last gives it away.
  final List<String> clues;
  @override
  final String pack;
}

/// One of the two things of a [PairItem].
@immutable
class PairSide {
  const PairSide({required this.emoji, required this.text, required this.traits, required this.says});

  factory PairSide.fromJson(Map<String, dynamic> j) {
    final traits = j.texts('traits');
    for (final t in traits) {
      must(PairItem.traits.containsKey(t), 'ما في صفة اسمها "$t"');
    }
    return PairSide(emoji: j.text('emoji'), text: j.text('text'), traits: traits, says: j.text('says'));
  }

  final String emoji, text;

  /// What it says about whoever takes it, some of [PairItem.traits].
  final List<String> traits;

  /// What سلّوم says to them.
  final String says;
}

/// «أقرا أفكارك»: two things to pick one of. سلّوم guesses which the player
/// takes, and what he takes himself never changes: whoever knows him knows it.
@immutable
class PairItem implements ContentItem {
  const PairItem({required this.id, required this.ask, required this.sides, required this.his, required this.why, required this.pack});

  factory PairItem.fromJson(Map<String, dynamic> j, String pack) {
    final sides = j.objects('sides').map(PairSide.fromJson).toList(), his = j['his'];
    must(sides.length == 2, '${sides.length} خيارات، والمطلوب 2');
    must(sides[0].text != sides[1].text, 'الخيارين نفس الشي');
    must(his == 1 || his == 2, '"his" لازم يكون 1 أو 2');
    return PairItem(id: j.text('id'), ask: j.text('ask'), sides: sides, his: (his as int) - 1, why: j.text('why'), pack: pack);
  }

  @override
  final String id;

  /// When, or for what: «نص الليل، والجوع مسكك…»
  final String ask;
  final List<PairSide> sides;

  /// Which one he takes, 0 or 1, and why. (In the files 1 or 2.)
  final int his;
  final String why;
  @override
  final String pack;

  /// What there is to know about somebody, two and two against each other,
  /// each with what سلّوم calls them for it.
  static const traits = {
    'home': 'بيتوتي',
    'out': 'راعي طلعات',
    'calm': 'رايق',
    'bold': 'جريء',
    'sweet': 'راعي حلا',
    'salty': 'راعي مالح',
    'tidy': 'مرتّب',
    'free': 'على البركة',
    'old': 'راعي قديم',
    'new': 'راعي جديد',
    'late': 'سهران',
    'early': 'راعي الصبح',
    'people': 'اجتماعي',
    'alone': 'يحب الهدوء',
    'save': 'موفّر',
    'spoil': 'كريم على نفسه',
    'head': 'عقلاني',
    'heart': 'قلبه يمشّيه',
  };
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

  /// What its place on the wheel shows. Dares of one sign look the same there.
  String get sign => kind ?? emoji;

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
