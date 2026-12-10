import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'room_backend.dart';

/// Rooms in Firestore:
/// - `rooms/{code}`: `state` (published by the host), `hostUid`, `expireAt`
/// - `rooms/{code}/inbox/{id}`: `from`, `body`, `at`; the host reads each
///   message once and deletes it.
///
/// Player ids are Firebase Auth (anonymous) uids, so the security rules can
/// check that only the host writes the room and that nobody sends as
/// someone else. See firestore.rules.
class FirestoreRoomBackend implements RoomBackend {
  FirestoreRoomBackend(this.db, this.uid, {Random? rnd}) : _rnd = rnd ?? Random();

  final FirebaseFirestore db;

  /// This phone's signed-in uid.
  final String uid;
  final Random _rnd;

  /// Rooms are swept a day after they were opened (a Firestore TTL policy
  /// on `expireAt`).
  static const lifetime = Duration(days: 1);

  CollectionReference<Map<String, dynamic>> get _rooms => db.collection('rooms');

  @override
  Future<String> create(Map<String, dynamic> state) async {
    for (var tries = 0; tries < 20; tries++) {
      final code = newRoomCode(_rnd);
      final ref = _rooms.doc(code);
      final created = await db.runTransaction((t) async {
        final snap = await t.get(ref);
        // A room left over from an earlier night may be reused once expired.
        final expired = snap.exists && ((snap.data()?['expireAt'] as Timestamp?)?.toDate().isBefore(DateTime.now()) ?? true);
        if (snap.exists && !expired) return false;
        t.set(ref, {
          'state': {...state, 'code': code},
          'hostUid': uid,
          'expireAt': Timestamp.fromDate(DateTime.now().add(lifetime)),
        });
        return true;
      });
      if (created) return code;
    }
    throw StateError('No free room code');
  }

  @override
  Future<bool> exists(String code) async => (await _rooms.doc(code).get()).exists;

  @override
  Future<void> publish(String code, Map<String, dynamic> state) => _rooms.doc(code).update({'state': state});

  @override
  Stream<Map<String, dynamic>?> watch(String code) =>
      _rooms.doc(code).snapshots().map((s) => s.exists ? (s.data()!['state'] as Map).cast<String, dynamic>() : null);

  @override
  Future<void> send(String code, String from, Map<String, dynamic> msg) =>
      _rooms.doc(code).collection('inbox').add({'from': from, 'body': msg, 'at': FieldValue.serverTimestamp()});

  @override
  Stream<RoomMessage> inbox(String code) {
    final seen = <String>{};
    final inbox = _rooms.doc(code).collection('inbox');
    return inbox.orderBy('at').snapshots().expand((snap) {
      final out = <RoomMessage>[];
      for (final c in snap.docChanges) {
        if (c.type != DocumentChangeType.added || !seen.add(c.doc.id)) continue;
        final d = c.doc.data()!;
        out.add(RoomMessage(d['from'] as String, (d['body'] as Map).cast<String, dynamic>()));
        unawaited(c.doc.reference.delete().catchError((_) {}));
      }
      return out;
    });
  }

  @override
  Future<void> close(String code) async {
    final ref = _rooms.doc(code);
    final left = await ref.collection('inbox').get();
    final batch = db.batch();
    for (final d in left.docs) {
      batch.delete(d.reference);
    }
    batch.delete(ref);
    await batch.commit();
  }
}
