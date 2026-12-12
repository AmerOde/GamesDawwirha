import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firestore_backend.dart';
import 'room_backend.dart';
import 'room_session.dart';

/// Firebase starting in the background, set by main(): true once it is up,
/// false if it failed. Never started (tests): online rooms stay hidden.
Future<bool>? firebaseStart;

/// Set when Firebase failed to start: the online entry hides.
bool firebaseFailed = false;

/// Whether this build can play online at all.
bool get onlineAvailable => onlineDev || (firebaseStart != null && !firebaseFailed);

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
final onlineProvider = FutureProvider<OnlineConnection>((ref) async {
  final ready = !onlineDev && await (firebaseStart ?? Future.value(false));
  if (!ready) {
    return OnlineConnection(MemoryRoomBackend(), 'u${Random().nextInt(1 << 30)}', local: true);
  }
  final auth = FirebaseAuth.instance;
  final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
  return OnlineConnection(FirestoreRoomBackend(FirebaseFirestore.instance, user.uid), user.uid);
});
