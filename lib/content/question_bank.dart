import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/models.dart';
import 'seen_store.dart';

/// Anything dealt from a deck: it belongs to a pack and may be family-safe.
abstract class ContentItem {
  String get id;
  ContentPack get pack;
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
  });

  factory TriviaItem.fromJson(Map<String, dynamic> j, ContentPack pack) => TriviaItem(
    id: j['id'] as String,
    category: j['category'] as String,
    text: j['text'] as String,
    answer: j['answer'] as String,
    wrong: (j['wrong'] as List).cast<String>(),
    familySafe: j['family'] as bool? ?? false,
    pack: pack,
    source: j['source'] as String?,
  );

  @override
  final String id;
  final String category;
  final String text;
  final String answer;
  final List<String> wrong;
  @override
  final bool familySafe;
  @override
  final ContentPack pack;
  final String? source;

  String get categoryLabel => switch (category) {
    'geo' => '🗺️ جغرافيا',
    'food' => '🍽️ أكل',
    'football' => '⚽ كورة',
    'heritage' => '🏛️ تراث',
    'science' => '🔬 علوم',
    'animals' => '🐾 حيوانات',
    _ => '💡 معلومات عامة',
  };
}

/// A "مين فينا أكثر واحد…؟" question.
@immutable
class WhoItem implements ContentItem {
  const WhoItem({required this.id, required this.text, required this.familySafe, required this.pack});

  factory WhoItem.fromJson(Map<String, dynamic> j, ContentPack pack) =>
      WhoItem(id: j['id'] as String, text: j['text'] as String, familySafe: j['family'] as bool? ?? false, pack: pack);

  @override
  final String id;
  final String text;
  @override
  final bool familySafe;
  @override
  final ContentPack pack;
}

/// A word for مثّلها.
@immutable
class ActWord implements ContentItem {
  const ActWord({required this.id, required this.category, required this.text, required this.familySafe, required this.pack});

  factory ActWord.fromJson(Map<String, dynamic> j, ContentPack pack) => ActWord(
    id: j['id'] as String,
    category: j['category'] as String,
    text: j['text'] as String,
    familySafe: j['family'] as bool? ?? false,
    pack: pack,
  );

  @override
  final String id;
  final String category;
  final String text;
  @override
  final bool familySafe;
  @override
  final ContentPack pack;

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

  factory ProverbItem.fromJson(Map<String, dynamic> j, ContentPack pack) => ProverbItem(
    id: j['id'] as String,
    region: j['region'] as String,
    start: j['start'] as String,
    end: j['end'] as String,
    meaning: j['meaning'] as String,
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
  final ContentPack pack;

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

  factory DareItem.fromJson(Map<String, dynamic> j, ContentPack pack) => DareItem(
    id: j['id'] as String,
    emoji: j['emoji'] as String,
    text: j['text'] as String,
    familySafe: j['family'] as bool? ?? false,
    pack: pack,
  );

  @override
  final String id;
  final String emoji;
  final String text;
  @override
  final bool familySafe;
  @override
  final ContentPack pack;
}

/// All content bundled with the app (offline-first). Packs downloaded from
/// Firestore will be merged in here later (build step 6).
class QuestionBank {
  QuestionBank({required this.trivia, this.who = const [], this.words = const [], this.proverbs = const [], this.dares = const []});

  final List<TriviaItem> trivia;
  final List<WhoItem> who;
  final List<ActWord> words;
  final List<ProverbItem> proverbs;
  final List<DareItem> dares;

  static Future<QuestionBank> loadBundled(AssetBundle bundle) async {
    Future<List<T>> load<T>(String file, T Function(Map<String, dynamic>, ContentPack) parse) async {
      final raw = jsonDecode(await bundle.loadString('assets/content/$file')) as Map<String, dynamic>;
      return (raw['items'] as List).cast<Map<String, dynamic>>().map((j) => parse(j, ContentPack.base)).toList();
    }

    return QuestionBank(
      trivia: await load('trivia_base.json', TriviaItem.fromJson),
      who: await load('who_base.json', WhoItem.fromJson),
      words: await load('act_base.json', ActWord.fromJson),
      proverbs: await load('proverbs_base.json', ProverbItem.fromJson),
      dares: await load('dares_base.json', DareItem.fromJson),
    );
  }

  /// A shuffled deck for one game, honoring the pack and family mode. With
  /// [seen], items this phone has not played yet come first, and every item
  /// dealt is remembered. When everything was seen, the cycle starts over.
  static QuestionDeck<T> deckFor<T extends ContentItem>(List<T> items, GameSettings s, [Random? rnd, SeenStore? seen]) {
    final pool = items.where((q) => q.pack == s.pack || q.pack == ContentPack.base).where((q) => !s.familyMode || q.familySafe).toList();
    if (seen == null) return QuestionDeck(pool, rnd);
    if (pool.isNotEmpty && pool.every((q) => seen.seen(q.id))) seen.forget(pool.map((q) => q.id));
    return QuestionDeck(pool, rnd, isFresh: (q) => !seen.seen(q.id), onDraw: (q) => seen.mark(q.id));
  }

  QuestionDeck<TriviaItem> triviaDeck(GameSettings s, [Random? rnd]) => deckFor(trivia, s, rnd);
}

/// Deals items without repeats until the deck runs out, then reshuffles.
class QuestionDeck<T> {
  /// [isFresh] marks items to deal before the rest on the first pass (the
  /// ones not played before); [onDraw] hears about every item dealt.
  QuestionDeck(List<T> items, Random? rnd, {bool Function(T)? isFresh, this.onDraw})
    : _all = List.unmodifiable(items),
      _rnd = rnd ?? Random() {
    _refill();
    if (isFresh != null) {
      // Draws come off the end: stale items go to the bottom of the pile.
      final fresh = _pile.where(isFresh).toList();
      _pile
        ..removeWhere(isFresh)
        ..addAll(fresh);
    }
  }

  final List<T> _all;
  final Random _rnd;
  final void Function(T)? onDraw;
  final _pile = <T>[];

  int get size => _all.length;

  void _refill() => _pile
    ..clear()
    ..addAll(_all)
    ..shuffle(_rnd);

  T draw() {
    if (_all.isEmpty) throw StateError('Empty deck');
    if (_pile.isEmpty) _refill();
    final item = _pile.removeLast();
    onDraw?.call(item);
    return item;
  }

  List<T> drawMany(int n) => [for (var i = 0; i < n; i++) draw()];
}

final questionBankProvider = FutureProvider<QuestionBank>((ref) => QuestionBank.loadBundled(rootBundle));
