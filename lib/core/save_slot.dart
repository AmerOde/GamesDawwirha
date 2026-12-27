import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'telemetry.dart';

/// One save in shared preferences: progress, a streak, the group.
///
/// A save this version cannot read (a bug, a newer version of the app, a
/// broken write) must not cost the player what they earned. So a spare copy is
/// kept from the start of the last launch that could read it, and the damaged
/// text is put aside before anything is written over it.
class SaveSlot<T> {
  /// No [_prefs]: nothing is kept (tests, or a phone without storage).
  SaveSlot(this._prefs, this.key, {required this.parse, required this.toJson, this.before = const {}});

  final SharedPreferences? _prefs;
  final String key;
  final T Function(Map<String, dynamic>) parse;
  final Map<String, dynamic> Function(T) toJson;

  /// Where older versions of the app kept it, newest first, and how to read it
  /// from there. Looked at while there is nothing under [key], and never
  /// written to, so an older version still finds its own.
  final Map<String, T Function(Map<String, dynamic>)> before;

  /// The saves already copied since the app started: the copy stays a launch
  /// behind, so something wrong written today can still be undone.
  static final _copied = <(SharedPreferences, String)>{};

  /// The save, or its spare copy when it cannot be read, or null.
  T? read() {
    var value = _read(key, parse);
    for (final MapEntry(key: old, value: parseOld) in before.entries) {
      value ??= _read(old, parseOld);
    }
    return value;
  }

  T? _read(String key, T Function(Map<String, dynamic>) parse) {
    final prefs = _prefs;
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

  /// Keeps [value]. A phone that cannot write (no space left) plays on without.
  Future<void> write(T value) => _put(key, jsonEncode(toJson(value)));

  Future<void> _put(String key, String text) async {
    try {
      await _prefs?.setString(key, text);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'write $key');
    }
  }
}
