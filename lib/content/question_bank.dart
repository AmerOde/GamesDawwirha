import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/models.dart';

/// One multiple-choice trivia item (fields follow GAME_DESIGN.md §7).
@immutable
class TriviaItem {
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

  final String id;
  final String category;
  final String text;
  final String answer;
  final List<String> wrong;
  final bool familySafe;
  final ContentPack pack;
  final String? source;

  String get categoryLabel => switch (category) {
    'geo' => '🗺️ جغرافيا',
    'food' => '🍽️ أكل',
    'football' => '⚽ كورة',
    'heritage' => '🏛️ تراث',
    _ => '💡 معلومات عامة',
  };
}

/// All content bundled with the app (offline-first). Packs downloaded from
/// Firestore will be merged in here later (build step 6).
class QuestionBank {
  QuestionBank(this.trivia);

  final List<TriviaItem> trivia;

  static Future<QuestionBank> loadBundled(AssetBundle bundle) async {
    final raw = jsonDecode(await bundle.loadString('assets/content/trivia_base.json')) as Map<String, dynamic>;
    final items = (raw['items'] as List).cast<Map<String, dynamic>>().map((j) => TriviaItem.fromJson(j, ContentPack.base)).toList();
    return QuestionBank(items);
  }

  /// A shuffled deck for one game, honoring the pack and family mode.
  QuestionDeck<TriviaItem> triviaDeck(GameSettings s, [Random? rnd]) => QuestionDeck(
    trivia.where((q) => q.pack == s.pack || q.pack == ContentPack.base).where((q) => !s.familyMode || q.familySafe).toList(),
    rnd,
  );
}

/// Deals items without repeats until the deck runs out, then reshuffles.
class QuestionDeck<T> {
  QuestionDeck(List<T> items, [Random? rnd]) : _all = List.unmodifiable(items), _rnd = rnd ?? Random() {
    _refill();
  }

  final List<T> _all;
  final Random _rnd;
  final _pile = <T>[];

  int get size => _all.length;

  void _refill() => _pile
    ..clear()
    ..addAll(_all)
    ..shuffle(_rnd);

  T draw() {
    if (_all.isEmpty) throw StateError('Empty deck');
    if (_pile.isEmpty) _refill();
    return _pile.removeLast();
  }
}

final questionBankProvider = FutureProvider<QuestionBank>((ref) => QuestionBank.loadBundled(rootBundle));
