import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/numbers.dart';
import '../core/telemetry.dart';
import 'content_file.dart';
import 'items.dart';
import 'packs.dart';
import 'release/content_control.dart';
import 'seen_store.dart';

export 'items.dart';

/// A kind of content the rounds deal from. Its files are `<file>_<pack>.json`,
/// and a pack's card says which kinds the pack has.
abstract class ContentKind<T extends ContentItem> {
  const ContentKind(this.file, {this.needed = true});

  static const ContentKind<TriviaItem> trivia = _Plain('trivia', TriviaItem.fromJson);
  static const ContentKind<WhoItem> who = _Plain('who', WhoItem.fromJson);
  static const ContentKind<ActWord> act = _Plain('act', ActWord.fromJson);
  static const ContentKind<ProverbItem> proverbs = _Plain('proverbs', ProverbItem.fromJson);
  static const ContentKind<DareItem> dares = _Plain('dares', DareItem.fromJson);
  static const dialects = DialectClips();
  static const ContentKind<RiddleItem> riddles = _Plain('riddles', RiddleItem.fromJson, needed: false);
  static const ContentKind<PairItem> pairs = _Plain('pairs', PairItem.fromJson, needed: false);

  /// What a سهرة of a group deals from, in the order it shuffles their decks.
  static const List<ContentKind> party = [trivia, who, act, proverbs, dares, dialects];

  /// What an evening against سلّوم deals from.
  static const List<ContentKind> solo = [trivia, proverbs, dialects, riddles, pairs];

  static const List<ContentKind> values = [...party, riddles, pairs];

  final String file;

  /// Whether a سهرة can't start without its base file. If not, a missing one
  /// just leaves its round out.
  final bool needed;

  /// How an item is read in [file], which belongs to [pack]. What this throws
  /// says why the item can't be played.
  T Function(Map<String, dynamic> json) reader(ContentFile file, String pack);

  /// The items of [file] that can be played.
  List<T> read(ContentFile file, String pack) => file.list('items', reader(file, pack));

  /// A shuffled deck of [bank]'s items of this kind (see [QuestionBank.deckFor]).
  QuestionDeck<T> deckFrom(QuestionBank bank, {String pack = ContentPack.baseId, Random? rnd, SeenStore? seen}) =>
      QuestionBank.deckFor(bank.of(this), pack: pack, rnd: rnd, seen: seen);

  List<T> _own(List<ContentItem> items) => List<T>.from(items);
}

/// Items that are played as they are written.
///
/// All of the game is for the whole family, so each item says `"family": true`:
/// whoever wrote it had children and grandparents in mind. One that doesn't
/// say so is not played.
class _Plain<T extends ContentItem> extends ContentKind<T> {
  const _Plain(super.file, this._parse, {super.needed});
  final T Function(Map<String, dynamic> json, String pack) _parse;

  @override
  T Function(Map<String, dynamic>) reader(ContentFile file, String pack) => (j) {
    must(j['family'] == true, 'مش مكتوب إنه بيناسب العيلة ("family": true)');
    return _parse(j, pack);
  };
}

/// تحدي اللهجات: each clip becomes a four-choice question, its own dialect and
/// three others from the list in the same file. A sentence that has a clip in
/// two dialects never gets one of them as a wrong answer for the other, and
/// neither does a clip whose `alike` names a dialect that says it just so.
class DialectClips extends ContentKind<TriviaItem> {
  const DialectClips() : super('dialects', needed: false);

  @override
  List<TriviaItem> read(ContentFile file, String pack, [Random? rnd]) => file.list('items', reader(file, pack, rnd));

  @override
  TriviaItem Function(Map<String, dynamic>) reader(ContentFile file, String pack, [Random? rnd]) {
    final names = {for (final d in file.json.objects('dialects')) d.text('id'): d.text('name')};
    final saidIn = <String, Set<String?>>{};
    for (final j in file.json['items'] as List) {
      if (j case {'text': final String text, 'dialect': final dialect}) (saidIn[plain(text)] ??= {}).add(names[dialect]);
    }
    final r = rnd ?? Random();
    return (j) {
      final text = j.text('text');
      final answer = names[j['dialect']] ?? (throw FormatException('ما في لهجة اسمها "${j['dialect']}"'));
      final alike = {
        if (j['alike'] != null)
          for (final id in j.texts('alike')) names[id] ?? (throw FormatException('ما في لهجة اسمها "$id"')),
      };
      final others = names.values.where((n) => !saidIn[plain(text)]!.contains(n) && !alike.contains(n)).toList()..shuffle(r);
      must(others.length >= PartyNumbers.triviaOptions - 1, 'ما ضل لهجات تكفي للأجوبة الغلط');
      return TriviaItem(
        id: j.text('id'),
        category: 'dialect',
        text: text,
        answer: answer,
        wrong: others.take(PartyNumbers.triviaOptions - 1).toList(),
        pack: pack,
        fact: '«$text» معناها: ${j.text('meaning')}',
        audio: j['audio'] as String?,
      );
    };
  }
}

/// All the content a سهرة deals from, by kind: the base pack's items, and
/// every other pack's.
class QuestionBank {
  QuestionBank(Map<ContentKind, List<ContentItem>> items) : _items = {for (final MapEntry(key: kind, :value) in items.entries) kind: kind._own(value)};

  final Map<ContentKind, List<ContentItem>> _items;

  List<T> of<T extends ContentItem>(ContentKind<T> kind) => _items[kind] as List<T>? ?? <T>[];

  /// Reads the files of every pack that can be played, also when that is not
  /// yet or not on this phone. One that is missing or broken leaves its items
  /// out and is reported; only the base files of the kinds a سهرة needs have to
  /// be there.
  static Future<QuestionBank> loadBundled(AssetBundle bundle, [List<ContentPack>? cards]) async {
    final packs = (cards ?? await loadPacks(bundle)).where((p) => p.opens).toList();
    Future<List<ContentItem>> load(ContentKind kind, String pack) async {
      final file = '${kind.file}_$pack.json';
      try {
        return kind.read(await ContentFile.read(bundle, file), pack);
      } catch (e, st) {
        if (kind.needed && pack == ContentPack.baseId) rethrow;
        Telemetry.error(e, st, where: file);
        return const [];
      }
    }

    // All of them at once. In a browser each is on its way for a while, and one
    // after the other they took six seconds.
    Future<List<ContentItem>> all(ContentKind kind) async => [
      for (final items in await Future.wait([
        for (final pack in packs)
          if (pack.has.contains(kind.file)) load(kind, pack.id),
      ]))
        ...items,
    ];
    return QuestionBank(Map.fromIterables(ContentKind.values, await Future.wait(ContentKind.values.map(all))));
  }

  /// A shuffled deck for one game. All of the chosen [pack]'s own items are
  /// dealt before the first of the base ones, which only fill in. With [seen],
  /// those that this phone has not played yet come before the others, those
  /// from long ago before the ones from lately, and every item dealt is
  /// remembered.
  static QuestionDeck<T> deckFor<T extends ContentItem>(List<T> items, {String pack = ContentPack.baseId, Random? rnd, SeenStore? seen}) {
    Iterable<T> from(String id) => items.where((q) => q.pack == id);
    final themed = pack != ContentPack.baseId;
    // The base items first, wherever their card is: what is dealt must not
    // depend on the order of the cards.
    final pool = [...from(ContentPack.baseId), if (themed) ...from(pack)];
    if (seen == null) return QuestionDeck(pool, rnd, rank: themed ? (q) => q.pack == pack ? 1 : 0 : null);
    final fresh = {
      for (final id in {ContentPack.baseId, pack}) id: _freshness(from(id), seen),
    };
    return QuestionDeck(pool, rnd, rank: (q) => (themed && q.pack == pack ? _fresh + 1 : 0) + fresh[q.pack]!(q), onDraw: (q) => seen.mark(q.id));
  }

  /// Not played yet.
  static const _fresh = 3;

  /// How long ago each of [items] was played: [_fresh] for never, and else 2, 1
  /// or 0 for the first, the middle and the last third of those that were. A
  /// third at a time, or a group would get the same questions in the same order.
  static int Function(ContentItem) _freshness(Iterable<ContentItem> items, SeenStore seen) {
    final played = [for (final q in items) ?seen.turnOf(q.id)]..sort();
    final third = played.length ~/ 3;
    return (q) => switch (seen.turnOf(q.id)) {
      null => _fresh,
      final turn when third > 0 && turn < played[third] => 2,
      final turn when third > 0 && turn < played[2 * third] => 1,
      _ => 0,
    };
  }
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

  /// What could be dealt next, to pick from: all of the top rank, or the next
  /// [atLeast] when those are fewer.
  List<T> next(int atLeast) {
    if (_pile.length < min(atLeast, _all.length)) _refill();
    final r = rank;
    final top = r == null ? _pile.length : _pile.reversed.takeWhile((q) => r(q) == r(_pile.last)).length;
    return _pile.reversed.take(max(top, atLeast)).toList();
  }

  /// Deals [item], one of the [next].
  T take(T item) {
    _pile.remove(item);
    onDraw?.call(item);
    return item;
  }
}

final questionBankProvider = FutureProvider<QuestionBank>((ref) async {
  final content = ref.watch(contentProvider);
  return QuestionBank.loadBundled(content, await ref.watch(packCardsProvider.future));
});
