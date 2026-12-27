import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/saves.dart';

/// Remembers which content ids this phone has already played, across
/// سهرات, so the next game deals what the group has not seen yet.
///
/// Once every item of a deck has been seen, that deck's ids are forgotten
/// and the cycle starts over (see QuestionBank.deckFor).
class SeenStore {
  SeenStore._(this._saves, this._ids);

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
  final Set<String> _ids;

  bool seen(String id) => _ids.contains(id);

  void mark(String id) {
    if (_ids.add(id)) _save();
  }

  void forget(Iterable<String> ids) {
    _ids.removeAll(ids);
    _save();
  }

  void _save() => _saves.keepWords(Save.seen, _ids);
}

final seenStoreProvider = FutureProvider<SeenStore>((ref) => SeenStore.load());
