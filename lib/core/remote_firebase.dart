import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/services.dart';

import 'firebase_start.dart';
import 'remote_control.dart';
import 'telemetry.dart';

/// The values from Firebase Remote Config. It costs nothing however often it
/// is asked: for a while it answers from its own copy, and a change in the
/// console comes by itself while the app is open.
class FirebaseRemote implements RemoteSource {
  FirebaseRemote({this.every = const Duration(hours: 1)});

  /// How long its own copy is good for.
  final Duration every;

  Future<FirebaseRemoteConfig>? _open;

  Future<FirebaseRemoteConfig> _config() => _open ??= () async {
    try {
      await FirebaseStart.ready();
      final config = FirebaseRemoteConfig.instance;
      await config.setConfigSettings(RemoteConfigSettings(fetchTimeout: const Duration(seconds: 20), minimumFetchInterval: every));
      return config;
    } catch (_) {
      _open = null;
      rethrow;
    }
  }();

  /// The server was there and said no: that is for us to hear about, unlike a
  /// phone without a signal.
  static const _refused = {'forbidden', 'remote-config-server-error', 'fetch-status'};

  @override
  Future<Map<String, String>> fetch() async {
    final config = await _config();
    try {
      await config.fetchAndActivate();
    } on FirebaseException catch (e, st) {
      if (_refused.contains(e.code)) Telemetry.error(e, st, where: 'remote config');
      rethrow;
    }
    return {
      for (final MapEntry(:key, :value) in config.getAll().entries)
        if (value.source == ValueSource.valueRemote) key: value.asString(),
    };
  }

  @override
  Stream<void> get changes async* {
    yield* (await _config()).onConfigUpdated;
  }
}

/// There is no emulator for Remote Config. With the others running (see
/// [FirebaseStart.emulator]) the values come from `assets/remote.json` on the
/// web server the game is opened from, looked at again every few seconds.
class EmulatedRemote implements RemoteSource {
  @override
  Future<Map<String, String>> fetch() async => Map<String, String>.from(jsonDecode(await rootBundle.loadString('assets/remote.json', cache: false)) as Map);

  @override
  Stream<void> get changes => Stream.periodic(const Duration(seconds: 3));
}
