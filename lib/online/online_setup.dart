import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firebase_start.dart';
import '../core/saves.dart';
import '../core/telemetry.dart';
import 'firestore_backend.dart';
import 'room_backend.dart';
import 'room_session.dart';

/// Whether this build can play online at all.
bool get onlineAvailable => onlineDev || FirebaseStart.enabled;

/// Where rooms live, and who this phone is there.
class OnlineConnection {
  const OnlineConnection(this.backend, this.uid, {this.local = false});
  final RoomBackend backend;
  final String uid;

  /// Rooms inside this app only (dev builds): bots can join them.
  final bool local;
}

/// Dev builds keep rooms in memory, with bots; store builds use Firestore,
/// signed in anonymously (no account, no personal data).
///
/// Fails when there is no connection. The screen says so, and invalidates
/// this to try again on the next tap.
final onlineProvider = FutureProvider<OnlineConnection>(retry: (_, _) => null, (ref) => _connect());

Future<OnlineConnection> _connect() async {
  if (onlineDev) return OnlineConnection(MemoryRoomBackend(), 'u${Random().nextInt(1 << 30)}', local: true);
  await FirebaseStart.ready();
  final uid = await _signIn(FirebaseAuth.instance);
  return OnlineConnection(_HostedRooms(_db, uid), uid);
}

/// Rooms are live or nothing: with the offline cache on, an answer given
/// without a signal could reach some other room days later.
final _db = () {
  final db = FirebaseFirestore.instance;
  db.settings = const Settings(persistenceEnabled: false);
  if (FirebaseStart.emulator.isNotEmpty) {
    db.useFirestoreEmulator(FirebaseStart.emulator, 8080);
    FirebaseAuth.instance.useAuthEmulator(FirebaseStart.emulator, 9099);
  }
  return db;
}();

Future<String> _signIn(FirebaseAuth auth) async {
  _db; // the emulator, if any, must be set before the first sign-in
  final known = auth.currentUser;
  if (known != null) {
    try {
      await known.getIdToken();
      return known.uid;
    } on FirebaseAuthException catch (e) {
      // Without a connection the sign-in is still good. Anything else means
      // the server no longer knows it: start over as someone new.
      if (e.code == 'network-request-failed') rethrow;
      await auth.signOut();
    }
  }
  return (await auth.signInAnonymously()).user!.uid;
}

/// Firestore rooms, with a note on this phone of the one it has open. If the
/// app is killed while hosting, the next launch closes what was left behind.
class _HostedRooms extends FirestoreRoomBackend {
  _HostedRooms(super.db, super.uid);

  @override
  Future<String> create(Map<String, dynamic> state) async {
    final code = await super.create(state);
    await openRoomNote(await Saves.open()).write((code, DateTime.now()));
    return code;
  }

  @override
  Future<void> close(String code) async {
    try {
      await super.close(code);
    } on FirebaseException catch (e) {
      // Not ours any more: it expired and someone else has the code now.
      if (e.code != 'permission-denied') rethrow;
    }
    // By now another room may be open.
    final note = openRoomNote(await Saves.open());
    if (note.read()?.$1 == code) await note.clear();
  }
}

/// The room this phone has open, and since when.
@visibleForTesting
SaveSlot<(String code, DateTime at)> openRoomNote(Saves saves) => SaveSlot(
  saves,
  Save.openRoom,
  parse: (j) => (j['code'] as String, DateTime.fromMillisecondsSinceEpoch(j['at'] as int)),
  toJson: (note) => {'code': note.$1, 'at': note.$2.millisecondsSinceEpoch},
);

/// Closes the room this phone was hosting when the app was killed, so its
/// names and scores don't stay online. Called once at launch; without such a
/// room it does nothing at all.
Future<void> closeLeftRoom() async {
  try {
    final left = openRoomNote(await Saves.open()).read();
    if (left == null) return;
    // In a browser another tab may be playing it right now.
    if (kIsWeb && DateTime.now().difference(left.$2) < const Duration(hours: 6)) return;
    await (await _connect()).backend.close(left.$1);
  } catch (e, st) {
    Telemetry.error(e, st, where: 'close left room');
  }
}

/// The name and picture this phone plays online with.
class OnlineMe {
  const OnlineMe(this.name, this.emoji);
  final String name;
  final String emoji;

  static Future<SaveSlot<OnlineMe>> _slot() async => SaveSlot(
    await Saves.open(),
    Save.onlineMe,
    parse: (j) => OnlineMe(j['name'] as String, j['emoji'] as String),
    toJson: (me) => {'name': me.name, 'emoji': me.emoji},
  );

  static Future<OnlineMe?> load() async {
    try {
      return (await _slot()).read();
    } catch (_) {
      return null;
    }
  }

  Future<void> save() async => (await _slot()).write(this);
}
