import 'package:flutter/foundation.dart';

/// Where crash reports and usage counts go. The app talks to [Telemetry]; a
/// sink is plugged in at start-up (see core/telemetry_firebase.dart), and
/// never in tests.
abstract class TelemetrySink {
  void error(Object error, StackTrace? stack, {required bool fatal, String? where});
  void event(String name, Map<String, Object> params);
}

/// Crash reports and anonymous counts, behind one door.
///
/// The rule for every call: no names, no text a player typed, no room codes.
/// Only what kind of thing happened ("a party started, 5 players, short").
class Telemetry {
  Telemetry._();

  static TelemetrySink? _sink;

  /// Errors from before a sink was ready, so a crash at start-up is not lost.
  static final _early = <(Object, StackTrace?, bool, String?)>[];

  static void plug(TelemetrySink sink) {
    _sink = sink;
    for (final (e, st, fatal, where) in _early) {
      sink.error(e, st, fatal: fatal, where: where);
    }
    _early.clear();
  }

  static void unplug() {
    _sink = null;
    _early.clear();
  }

  /// Something failed but the game went on ([fatal]: nothing caught it).
  static void error(Object e, StackTrace? st, {bool fatal = false, String? where}) {
    // It quotes the text it choked on, which may be a save with names in it.
    if (e is FormatException) e = FormatException(e.message, null, e.offset);
    debugPrint('${where ?? 'error'}: $e');
    final sink = _sink;
    if (sink == null) {
      if (_early.length < 10) _early.add((e, st, fatal, where));
      return;
    }
    _quiet(() => sink.error(e, st, fatal: fatal, where: where));
  }

  /// Something worth counting happened.
  static void event(String name, [Map<String, Object> params = const {}]) {
    final sink = _sink;
    if (sink != null) _quiet(() => sink.event(name, params));
  }

  /// Reporting must never be the thing that breaks the game.
  static void _quiet(void Function() f) {
    try {
      f();
    } catch (e) {
      debugPrint('Telemetry: $e');
    }
  }
}
