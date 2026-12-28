import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'remote.dart';
import 'saves.dart';
import 'telemetry.dart';

/// Where the values of a [Remote] come from.
abstract interface class RemoteSource {
  /// The values as this phone should have them now. Fails when they can't be
  /// had, without a connection for example.
  Future<Map<String, String>> fetch();

  /// Says so when they change while the app is open. Listened to after the
  /// first [fetch].
  Stream<void> get changes;
}

/// Keeps the last values on the phone, so that a switch thrown last week also
/// counts for someone without a signal tonight.
class RemoteStore {
  RemoteStore(Saves saves) : _slot = SaveSlot(saves, Save.remote, parse: Map<String, String>.from, toJson: (v) => v);

  /// Keeps nothing: for tests, or when there is no storage.
  RemoteStore.memory() : this(const Saves.nowhere());

  static Future<RemoteStore> load() async {
    try {
      return RemoteStore(await Saves.open());
    } catch (e, st) {
      Telemetry.error(e, st, where: 'remote store');
      return RemoteStore.memory();
    }
  }

  final SaveSlot<Map<String, String>> _slot;
  late Map<String, String> _values = _slot.read() ?? const {};

  Map<String, String> get values => _values;

  void keep(Map<String, String> values) {
    _values = values;
    _slot.write(values);
  }
}

/// The values from the last launch; main() loads them before the first screen.
final remoteStoreProvider = Provider<RemoteStore>((ref) => RemoteStore.memory());

/// The [Remote] in force. It starts from what the phone kept, and main() has it
/// [follow] Firebase. Whoever uses a value decides when it may change under the
/// players: a سهرة takes its own at the start and keeps them.
class RemoteController extends Notifier<Remote> {
  RemoteSource? _source;
  Timer? _soon;

  /// What was on the last time the clock was looked at.
  (RemoteEvent?, Maintenance?) _on = (null, null);

  @override
  Remote build() {
    final remote = Remote.read(ref.watch(remoteStoreProvider).values);
    ref.onDispose(() => _soon?.cancel());
    _wait(remote);
    return remote;
  }

  /// An event or a closing begins and ends by itself: whoever shows it is told
  /// when it does.
  void _wait(Remote remote) {
    _on = (remote.event, remote.maintenance);
    _soon?.cancel();
    final at = remote.nextChange;
    if (at == null) return;
    // A browser can't wait longer than some 24 days in one go.
    final wait = at.difference(clock.now());
    _soon = Timer(wait < const Duration(days: 1) ? wait : const Duration(days: 1), _lookAtTheClock);
  }

  void _lookAtTheClock() {
    final before = _on;
    _wait(state);
    if (_on != before) ref.notifyListeners();
  }

  /// Keeps up with [source]: now, each time the app comes back to the front,
  /// and when it says that something changed.
  Future<void> follow(RemoteSource source) async {
    _source = source;
    // The phone slept meanwhile, and timers with it.
    final life = AppLifecycleListener(
      onResume: () {
        _lookAtTheClock();
        refresh();
      },
    );
    ref.onDispose(life.dispose);
    await refresh();
    if (!ref.mounted) return;
    final changes = source.changes.listen((_) => refresh(), onError: (Object e) => debugPrint('remote changes: $e'));
    ref.onDispose(changes.cancel);
  }

  /// Asks for the values once. When they can't be had the old ones stay, and
  /// the next time the app comes to the front asks again.
  Future<void> refresh() async {
    final source = _source;
    if (source == null) return;
    final Map<String, String> values;
    try {
      values = await source.fetch();
    } catch (e) {
      debugPrint('remote: $e');
      return;
    }
    if (!ref.mounted) return;
    final store = ref.read(remoteStoreProvider);
    if (mapEquals(values, store.values)) return;
    store.keep(values);
    final remote = Remote.read(values);
    _wait(remote);
    state = remote;
  }
}

final remoteProvider = NotifierProvider<RemoteController, Remote>(RemoteController.new);
