import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/telemetry.dart';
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
    this.level = 2,
    this.fact,
    this.audio,
  });

  factory TriviaItem.fromJson(Map<String, dynamic> j, ContentPack pack) => TriviaItem(
    id: j['id'] as String,
    category: j['category'] as String,
    text: j['text'] as String,
    answer: j['answer'] as String,
    wrong: List.from(j['wrong'] as List),
    familySafe: j['family'] as bool? ?? false,
    pack: pack,
    source: j['source'] as String?,
    level: j['level'] as int? ?? 2,
    fact: j['fact'] as String?,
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

  factory ActWord.fromJson(Map<String, dynamic> j, ContentPack pack) =>
      ActWord(id: j['id'] as String, category: j['category'] as String, text: j['text'] as String, familySafe: j['family'] as bool? ?? false, pack: pack);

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

  factory DareItem.fromJson(Map<String, dynamic> j, ContentPack pack) =>
      DareItem(id: j['id'] as String, emoji: j['emoji'] as String, text: j['text'] as String, familySafe: j['family'] as bool? ?? false, pack: pack);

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
  QuestionBank({required this.trivia, this.who = const [], this.words = const [], this.proverbs = const [], this.dares = const [], this.dialects = const []});

  final List<TriviaItem> trivia;
  final List<WhoItem> who;
  final List<ActWord> words;
  final List<ProverbItem> proverbs;
  final List<DareItem> dares;

  /// تحدي اللهجات clips, as four-choice questions: the answer is the dialect.
  final List<TriviaItem> dialects;

  /// The packs whose files ship inside the app, besides [ContentPack.base].
  /// A pack's file for one kind is `assets/content/<kind>_<pack>.json`; a
  /// pack may skip a kind (the base items fill in).
  static const bundledPacks = [ContentPack.ramadan, ContentPack.family, ContentPack.jordan, ContentPack.youth, ContentPack.football];

  /// Read without the bundle's cache, here and for every content file: it
  /// would remember a failed load, and trying again would never help.
  static Future<QuestionBank> loadBundled(AssetBundle bundle) async {
    Future<List<T>> load<T>(String kind, T Function(Map<String, dynamic>, ContentPack) parse) async {
      final out = <T>[];
      for (final pack in [ContentPack.base, ...bundledPacks]) {
        final file = '${kind}_${pack.name}.json';
        // A pack may not have every kind yet: skip a missing or unreadable file
        // (on the web a missing file can come back as an HTML page).
        final List<Object?> items;
        try {
          final text = await bundle.loadString('assets/content/$file', cache: false);
          items = (jsonDecode(text) as Map<String, dynamic>)['items'] as List;
        } catch (e, st) {
          if (pack == ContentPack.base) rethrow;
          if (e is! FlutterError) Telemetry.error(e, st, where: file);
          continue;
        }
        out.addAll(parseItems(items, (j) => parse(j, pack), file: file));
      }
      return out;
    }

    return QuestionBank(
      trivia: await load('trivia', TriviaItem.fromJson),
      who: await load('who', WhoItem.fromJson),
      words: await load('act', ActWord.fromJson),
      proverbs: await load('proverbs', ProverbItem.fromJson),
      dares: await load('dares', DareItem.fromJson),
      dialects: await _loadDialects(bundle),
    );
  }

  /// Reads each item by itself: one that is wrong is left out and reported,
  /// and the rest of the file still plays.
  static List<T> parseItems<T>(List<Object?> items, T Function(Map<String, dynamic>) parse, {required String file}) {
    final out = <T>[];
    for (final (i, j) in items.indexed) {
      try {
        out.add(parse(j as Map<String, dynamic>));
      } catch (e, st) {
        Telemetry.error(e, st, where: '$file item ${i + 1}');
      }
    }
    return out;
  }

  /// Each clip becomes a question whose choices are its dialect and three
  /// others. A missing or broken file just leaves the round out.
  static Future<List<TriviaItem>> _loadDialects(AssetBundle bundle) async {
    try {
      return parseDialects(await bundle.loadString('assets/content/dialects_base.json', cache: false));
    } catch (e, st) {
      Telemetry.error(e, st, where: 'dialects');
      return const [];
    }
  }

  /// The questions in a dialects file (see [_loadDialects]).
  static List<TriviaItem> parseDialects(String json, [Random? rnd]) {
    final raw = jsonDecode(json) as Map<String, dynamic>;
    final names = {for (final d in (raw['dialects'] as List).cast<Map<String, dynamic>>()) d['id'] as String: d['name'] as String};
    final r = rnd ?? Random();
    return parseItems(raw['items'] as List, (j) {
      final answer = names[j['dialect']] ?? (throw StateError('no such dialect'));
      return TriviaItem(
        id: j['id'] as String,
        category: 'dialect',
        text: j['text'] as String,
        answer: answer,
        wrong: (names.values.where((n) => n != answer).toList()..shuffle(r)).take(3).toList(),
        familySafe: true,
        pack: ContentPack.base,
        fact: '«${j['text']}» معناها: ${j['meaning']}',
        audio: j['audio'] as String?,
      );
    }, file: 'dialects_base.json');
  }

  /// A shuffled deck for one game, honoring the pack and family mode. The
  /// chosen pack's own items are dealt before the base ones that fill in.
  /// With [seen], items this phone has not played yet come first, and every
  /// item dealt is remembered. When everything was seen, the cycle starts over.
  static QuestionDeck<T> deckFor<T extends ContentItem>(List<T> items, GameSettings s, [Random? rnd, SeenStore? seen]) {
    final pool = items.where((q) => q.pack == s.pack || q.pack == ContentPack.base).where((q) => !s.familyMode || q.familySafe).toList();
    final themed = s.pack != ContentPack.base;
    int packRank(T q) => themed && q.pack == s.pack ? 1 : 0;
    if (seen == null) return QuestionDeck(pool, rnd, rank: themed ? packRank : null);
    if (pool.isNotEmpty && pool.every((q) => seen.seen(q.id))) seen.forget(pool.map((q) => q.id));
    return QuestionDeck(pool, rnd, rank: (q) => (seen.seen(q.id) ? 0 : 2) + packRank(q), onDraw: (q) => seen.mark(q.id));
  }

  QuestionDeck<TriviaItem> triviaDeck(GameSettings s, [Random? rnd]) => deckFor(trivia, s, rnd);
}

/// Deals items without repeats until the deck runs out, then reshuffles.
class QuestionDeck<T> {
  /// [rank] orders each shuffle: higher ranks are dealt first (items not
  /// played before, the chosen pack's own); [onDraw] hears about every item dealt.
  QuestionDeck(List<T> items, Random? rnd, {this.rank, this.onDraw}) : _all = List.unmodifiable(items), _rnd = rnd ?? Random() {
    _refill();
  }

  final List<T> _all;
  final Random _rnd;
  final int Function(T)? rank;
  final void Function(T)? onDraw;
  final _pile = <T>[];

  int get size => _all.length;

  void _refill() {
    final shuffled = [..._all]..shuffle(_rnd);
    _pile.clear();
    final r = rank;
    if (r == null) {
      _pile.addAll(shuffled);
      return;
    }
    // Draws come off the end: lower ranks go to the bottom, and each rank
    // keeps its shuffled order.
    final ranks = {for (final q in shuffled) r(q)}.toList()..sort();
    for (final k in ranks) {
      _pile.addAll(shuffled.where((q) => r(q) == k));
    }
  }

  /// The next item. With [prefer], the first one it accepts among those of
  /// the top rank (so unseen and own-pack items still come first), else the
  /// next one anyway.
  T draw({bool Function(T)? prefer}) {
    if (_all.isEmpty) throw StateError('Empty deck');
    if (_pile.isEmpty) _refill();
    var at = _pile.length - 1;
    final r = rank;
    if (prefer != null) {
      final top = r?.call(_pile.last);
      for (var i = _pile.length - 1; i >= 0 && (r == null || r(_pile[i]) == top); i--) {
        if (prefer(_pile[i])) {
          at = i;
          break;
        }
      }
    }
    final item = _pile.removeAt(at);
    onDraw?.call(item);
    return item;
  }

  List<T> drawMany(int n) => [for (var i = 0; i < n; i++) draw()];
}

final questionBankProvider = FutureProvider<QuestionBank>((ref) => QuestionBank.loadBundled(rootBundle));
