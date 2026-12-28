import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

/// The one way to Firebase. It serves the online rooms, the crash reports and
/// what changes without an update (core/remote.dart and content/release/), and
/// the game never waits for it. main() starts it in the background; whoever
/// needs it awaits [ready], which tries again if the last start failed.
class FirebaseStart {
  FirebaseStart._();

  /// Set by main(). Tests never start Firebase.
  static bool enabled = false;

  /// Runs everything online against the Firestore and Auth emulators on this
  /// host, to play whole rooms without touching the real project:
  /// `--dart-define=FIREBASE_EMULATOR=localhost`. On a phone, localhost is this
  /// computer after `adb reverse tcp:8080 tcp:8080` (and 9099).
  static const emulator = String.fromEnvironment('FIREBASE_EMULATOR');

  static Future<void>? _up;

  static Future<void> ready() {
    if (!enabled) return Future.error(StateError('Firebase is off in this build'));
    return _up ??= _start();
  }

  static Future<void> _start() async {
    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      await Firebase.initializeApp(options: emulator.isEmpty ? options : options.copyWith(projectId: 'demo-dawwirha'));
    } catch (_) {
      _up = null;
      rethrow;
    }
  }

  /// The database, once [ready]. It keeps nothing on the phone. Rooms are live
  /// or nothing: with its cache on, an answer given without a signal could
  /// reach some other room days later. Content has a shelf of its own.
  static final FirebaseFirestore db = () {
    final db = FirebaseFirestore.instance;
    db.settings = const Settings(persistenceEnabled: false);
    if (emulator.isNotEmpty) db.useFirestoreEmulator(emulator, 8080, automaticHostMapping: false);
    return db;
  }();

  /// Who this phone is, once [ready].
  static final FirebaseAuth auth = () {
    final auth = FirebaseAuth.instance;
    if (emulator.isNotEmpty) auth.useAuthEmulator(emulator, 9099, automaticHostMapping: false);
    return auth;
  }();
}
