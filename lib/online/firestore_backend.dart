import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'room_backend.dart';

/// Rooms in Firestore:
/// - `rooms/{code}`: `state` (published by the host), `hostUid`, `openedAt`
/// - `rooms/{code}/inbox/{id}`: `from`, `to` (the host), `body`, `at`; the
///   host reads each message once and deletes it.
/// - `hosts/{uid}`: the one room this host has open, so nobody can take all
///   the codes, and a room left behind by a crash goes when the next opens.
///
/// Player ids are Firebase Auth (anonymous) uids, so the security rules can
/// check that only the host writes the room, that nobody sends as someone
/// else, and that only the host reads the messages. See firestore.rules.
class FirestoreRoomBackend implements RoomBackend {
  FirestoreRoomBackend(this.db, this.uid, {Random? rnd}) : _rnd = rnd ?? Random();

  final FirebaseFirestore db;

  /// This phone's signed-in uid.
  final String uid;
  final Random _rnd;

  /// A room's code is free again this long after it was opened.
  static const lifetime = Duration(days: 1);

  CollectionReference<Map<String, dynamic>> get _rooms => db.collection('rooms');
  DocumentReference<Map<String, dynamic>> get _mine => db.collection('hosts').doc(uid);

  /// Whom to send each room's messages to.
  final _hostOf = <String, String>{};

  // Times are the server's, not the phone's: a phone with a wrong clock can
  // open rooms like any other.
  static bool _expired(Map<String, dynamic> room) => switch (room['openedAt']) {
    final Timestamp at => at.toDate().add(lifetime).isBefore(DateTime.now()),
    // Rooms opened by the first web version carried their end instead.
    _ => switch (room['expireAt']) {
      final Timestamp end => end.toDate().isBefore(DateTime.now()),
      _ => true,
    },
  };

  /// The published state in a room document, noting who its host is.
  Map<String, dynamic>? _stateOf(String code, Map<String, dynamic>? room) {
    final state = room?['state'], host = room?['hostUid'];
    if (state is! Map || host is! String) return null;
    _hostOf[code] = host;
    return state.cast<String, dynamic>();
  }

  @override
  Future<String> create(Map<String, dynamic> state) async {
    for (var tries = 0; tries < 20; tries++) {
      final code = newRoomCode(_rnd);
      final ref = _rooms.doc(code);
      String? left;
      final created = await db.runTransaction((t) async {
        // A room left over from an earlier night may be reused once expired.
        final there = (await t.get(ref)).data();
        if (there != null && !_expired(there)) return false;
        final last = (await t.get(_mine)).data()?['code'];
        left = null;
        if (last is String && last != code) {
          final old = await t.get(_rooms.doc(last));
          if (old.data()?['hostUid'] == uid) {
            left = last;
            t.delete(old.reference);
          }
        }
        t
          ..set(ref, {
            'state': {...state, 'code': code},
            'hostUid': uid,
            'openedAt': FieldValue.serverTimestamp(),
          })
          ..set(_mine, {'code': code, 'at': FieldValue.serverTimestamp()});
        return true;
      });
      if (!created) continue;
      _hostOf[code] = uid;
      if (left != null) unawaited(_clearInbox(left!).catchError((_) {}));
      return code;
    }
    throw StateError('No free room code');
  }

  @override
  Future<Map<String, dynamic>?> peek(String code) async {
    final room = (await _rooms.doc(code).get()).data();
    return room == null || _expired(room) ? null : _stateOf(code, room);
  }

  @override
  Future<void> publish(String code, Map<String, dynamic> state) => _rooms.doc(code).update({'state': state});

  @override
  Stream<Map<String, dynamic>?> watch(String code) => _rooms
      .doc(code)
      .snapshots()
      // Offline, "not in the cache" also comes as a missing document. Only
      // the server's word closes the room.
      .where((s) => s.exists || !s.metadata.isFromCache)
      .map((s) => _stateOf(code, s.data()));

  @override
  Future<void> send(String code, String from, Map<String, dynamic> msg) async {
    if (!_hostOf.containsKey(code)) await peek(code);
    final to = _hostOf[code];
    if (to == null) return;
    await _rooms.doc(code).collection('inbox').add({'from': from, 'to': to, 'body': msg, 'at': FieldValue.serverTimestamp()});
  }

  Query<Map<String, dynamic>> _inbox(String code) => _rooms.doc(code).collection('inbox').where('to', isEqualTo: uid);

  @override
  Stream<RoomMessage> inbox(String code) {
    final seen = <String>{};
    return _inbox(code).snapshots().expand((snap) {
      final fresh = [
        for (final c in snap.docChanges)
          if (c.type == DocumentChangeType.added && seen.add(c.doc.id)) c.doc,
      ];
      // In the order they were sent: a query on `to` alone comes by id.
      int at(DocumentSnapshot<Map<String, dynamic>> d) => switch (d.data()?['at']) {
        final Timestamp t => t.microsecondsSinceEpoch,
        _ => 0x10000000000000,
      };
      fresh.sort((a, b) => at(a).compareTo(at(b)));
      final out = <RoomMessage>[];
      for (final d in fresh) {
        final from = d.data()?['from'], body = d.data()?['body'];
        if (from is String && body is Map) out.add(RoomMessage(from, body.cast<String, dynamic>()));
        unawaited(d.reference.delete().catchError((_) {}));
      }
      return out;
    });
  }

  @override
  Stream<bool> reachable(String code) {
    // On top of the listener this phone has open anyway (the host its inbox,
    // the others the room), so it reads nothing more.
    final from = _hostOf[code] == uid
        ? _inbox(code).snapshots(includeMetadataChanges: true).map((s) => s.metadata)
        : _rooms.doc(code).snapshots(includeMetadataChanges: true).map((s) => s.metadata);
    return from.map((m) => !m.isFromCache).distinct();
  }

  /// Deletes the messages left for this host, a batch at a time.
  Future<void> _clearInbox(String code) async {
    while (true) {
      final left = await _inbox(code).limit(300).get();
      if (left.docs.isEmpty) return;
      final batch = db.batch();
      for (final d in left.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      if (left.docs.length < 300) return;
    }
  }

  @override
  Future<void> close(String code) async {
    // The room goes first, so its phones hear about it at once.
    final batch = db.batch()
      ..delete(_rooms.doc(code))
      ..delete(_mine);
    await batch.commit();
    await _clearInbox(code);
  }
}
