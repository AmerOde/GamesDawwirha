import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

/// Firebase serves the online rooms and the crash reports, nothing else, so
/// the game never waits for it. main() starts it in the background; whoever
/// needs it awaits [ready], which tries again if the last start failed.
class FirebaseStart {
  FirebaseStart._();

  /// Set by main(). Tests never start Firebase.
  static bool enabled = false;

  /// Runs the online side against the Firestore and Auth emulators on this
  /// host, to play whole rooms without touching the real project:
  /// `--dart-define=FIREBASE_EMULATOR=localhost` (web builds).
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
}
