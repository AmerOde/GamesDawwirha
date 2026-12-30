import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'telemetry.dart';

/// Everything the game keeps on a phone. Nothing else in the app touches the
/// storage, so this list is the place to look before changing, clearing or
/// moving what players have.
///
/// A name is for good: phones out there already keep something under it. When
/// a save changes shape, give it a new name here and read the old one through
/// [SaveSlot.before].
enum Save {
  /// The group of the last سهرة and its settings: `PartyStore`.
  party('party_v1'),

  /// The stars of each case solved: `CaseStore`.
  cases('cases_v1'),

  /// The streak, and how today's puzzle is going: `DailyStore`.
  daily('daily_v1'),

  /// XP, stars, titles and friends in عالم حربوق: `HarbouqStore`.
  harbouq('harbouq_v2'),

  /// The same, from before levels had names. Only read.
  harbouqByPlace('harbouq_v1'),

  /// The questions this phone has seen, so new ones come first: `SeenStore`.
  seen('seen_content_v1'),

  /// The evenings against سلّوم: `SoloStore`.
  solo('solo_v1'),

  /// What decides when an ad may show: `AdPolicyStore`.
  ads('ads_v1'),

  /// The sound is off: `Sfx`.
  muted('sfx.muted'),

  /// «الموسيقى», once the player has chosen: `Music`.
  music('music_v1'),

  /// «إحصائيات الاستخدام», once the player has chosen: `UsageStats`.
  stats('stats_v1'),

  /// The name and picture for online rooms: `OnlineMe`.
  onlineMe('online_me_v1'),

  /// The online room this phone has open right now: online_setup.dart.
  openRoom('open_room_v1'),

  /// The last switches and numbers that came from afar: `RemoteStore`.
  remote('remote_v1'),

  /// The number this phone drew, for packs that only some phones get:
  /// `lotProvider`.
  lot('lot_v1'),

  /// Which releases of the content are on the phone: `ReleaseStore`.
  content('content_v1');

  const Save(this.key);
  final String key;
}

/// The phone's storage, and the only way to it.
///
/// Something unreadable counts as nothing there, and a phone that cannot write
/// (no space left) plays on without.
class Saves {
  Saves._(this._prefs);

  /// Keeps nothing: for tests, or when there is no storage.
  const Saves.nowhere() : _prefs = null;

  /// Fails when the phone will not open its storage (a browser that blocks it).
  static Future<Saves> open() async => Saves._(await SharedPreferences.getInstance());

  /// From now on whoever opens it finds it empty, and what is written is gone
  /// with the app. For trying the game out without touching what is kept.
  static void onlyForNow() => SharedPreferencesStorePlatform.instance = InMemorySharedPreferencesStore.empty();

  final SharedPreferences? _prefs;

  bool? flag(Save save) => switch (_prefs?.get(save.key)) {
    final bool on => on,
    _ => null,
  };

  Future<void> keepFlag(Save save, bool on) => _try(save.key, (prefs) => prefs.setBool(save.key, on));

  Set<String> words(Save save) => switch (_prefs?.get(save.key)) {
    final List<Object?> words => words.whereType<String>().toSet(),
    _ => {},
  };

  Future<void> keepWords(Save save, Iterable<String> words) => _try(save.key, (prefs) => prefs.setStringList(save.key, words.toList()));

  Future<void> _try(String key, Future<bool> Function(SharedPreferences) write) async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await write(prefs);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'write $key');
    }
  }
}

/// One save kept as JSON: progress, a streak, the group.
///
/// A save this version cannot read (a bug, a newer version of the app, a
/// broken write) must not cost the player what they earned. So a spare copy is
/// kept from the start of the last launch that could read it, and the damaged
/// text is put aside before anything is written over it.
class SaveSlot<T> {
  SaveSlot(this._saves, this.save, {required this.parse, required this.toJson, this.before = const {}});

  final Saves _saves;
  final Save save;
  final T Function(Map<String, dynamic>) parse;
  final Map<String, dynamic> Function(T) toJson;

  /// Where older versions of the app kept it, newest first, and how to read it
  /// from there. Looked at while there is nothing under [save], and never
  /// written to, so an older version still finds its own.
  final Map<Save, T Function(Map<String, dynamic>)> before;

  /// The saves already copied since the app started: the copy stays a launch
  /// behind, so something wrong written today can still be undone.
  static final _copied = <(SharedPreferences, String)>{};

  /// The save, or its spare copy when it cannot be read, or null.
  T? read() {
    var value = _read(save.key, parse);
    for (final MapEntry(key: old, value: parseOld) in before.entries) {
      value ??= _read(old.key, parseOld);
    }
    return value;
  }

  T? _read(String key, T Function(Map<String, dynamic>) parse) {
    final prefs = _saves._prefs;
    if (prefs == null) return null;
    T parsed(Object text) => parse(jsonDecode(text as String) as Map<String, dynamic>);
    final main = prefs.get(key);
    if (main != null) {
      try {
        final value = parsed(main);
        if (_copied.add((prefs, key))) unawaited(_put('$key.bak', main as String));
        return value;
      } catch (e, st) {
        Telemetry.error(e, st, where: 'save $key');
        unawaited(_put('$key.broken', '$main'));
      }
    }
    final spare = prefs.get('$key.bak');
    if (spare == null) return null;
    try {
      return parsed(spare);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'spare save $key');
      return null;
    }
  }

  Future<void> write(T value) => _put(save.key, jsonEncode(toJson(value)));

  /// Forgets it, spare copies and older names included.
  Future<void> clear() async {
    for (final key in [save.key, for (final old in before.keys) old.key]) {
      for (final name in [key, '$key.bak', '$key.broken']) {
        await _saves._try(name, (prefs) => prefs.remove(name));
      }
    }
  }

  Future<void> _put(String key, String text) => _saves._try(key, (prefs) => prefs.setString(key, text));
}
