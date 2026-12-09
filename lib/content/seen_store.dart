import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which content ids this phone has already played, across
/// سهرات, so the next game deals what the group has not seen yet.
///
/// Once every item of a deck has been seen, that deck's ids are forgotten
/// and the cycle starts over (see QuestionBank.deckFor).
class SeenStore {
  SeenStore._(this._prefs, this._ids);

  /// Not persisted: for tests, or when storage is unavailable.
  SeenStore.memory([Iterable<String> ids = const []]) : _prefs = null, _ids = ids.toSet();

  static const _key = 'seen_content_v1';

  static Future<SeenStore> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return SeenStore._(prefs, (prefs.getStringList(_key) ?? const []).toSet());
    } catch (_) {
      return SeenStore.memory();
    }
  }

  final SharedPreferences? _prefs;
  final Set<String> _ids;

  bool seen(String id) => _ids.contains(id);

  void mark(String id) {
    if (_ids.add(id)) _save();
  }

  void forget(Iterable<String> ids) {
    _ids.removeAll(ids);
    _save();
  }

  void _save() => _prefs?.setStringList(_key, _ids.toList());
}

final seenStoreProvider = FutureProvider<SeenStore>((ref) => SeenStore.load());
