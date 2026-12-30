import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/saves.dart';

/// Remembers which content ids this phone has already played, across
/// سهرات, and in what order: the next game deals what the group has not seen
/// yet, and then what it saw the longest ago (see QuestionBank.deckFor).
class SeenStore {
  SeenStore._(this._saves, Iterable<String> ids) {
    for (final id in ids) {
      _turns[id] = _count++;
    }
  }

  /// Not persisted: for tests, or when storage is unavailable.
  SeenStore.memory([Iterable<String> ids = const []]) : this._(const Saves.nowhere(), ids.toSet());

  static Future<SeenStore> load() async {
    try {
      final saves = await Saves.open();
      return SeenStore._(saves, saves.words(Save.seen));
    } catch (_) {
      return SeenStore.memory();
    }
  }

  final Saves _saves;

  /// The one played last comes last.
  final _turns = <String, int>{};
  int _count = 0;

  bool seen(String id) => _turns.containsKey(id);

  /// When it was played last: the later, the higher. Null for never.
  int? turnOf(String id) => _turns[id];

  void mark(String id) {
    _turns.remove(id);
    _turns[id] = _count++;
    _saves.keepWords(Save.seen, _turns.keys);
  }
}

final seenStoreProvider = FutureProvider<SeenStore>((ref) => SeenStore.load());
