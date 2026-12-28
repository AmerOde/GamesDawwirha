import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../content/release/release.dart';
import '../content/release/releases_firestore.dart';
import '../core/firebase_start.dart';
import 'desk.dart';

/// The desk in Firebase, where firestore.rules says who may do what.
///
/// It signs in for itself: the game in the same browser stays who it was.
class FirebaseDesk implements Desk {
  static const _wait = Duration(seconds: 60);

  final _read = FirestoreReleases();

  late final Future<(FirebaseFirestore, FirebaseAuth)> _open = () async {
    await FirebaseStart.ready();
    final app = await Firebase.initializeApp(name: 'content', options: Firebase.app().options);
    final db = FirebaseFirestore.instanceFor(app: app)..settings = const Settings(persistenceEnabled: false);
    final auth = FirebaseAuth.instanceFor(app: app);
    if (FirebaseStart.emulator.isNotEmpty) {
      db.useFirestoreEmulator(FirebaseStart.emulator, 8080);
      await auth.useAuthEmulator(FirebaseStart.emulator, 9099);
    }
    return (db, auth);
  }();

  /// Answers [question], or says what is wrong in words for the owner.
  Future<T> _ask<T>(Future<T> Function(FirebaseFirestore db, FirebaseAuth auth) question, {Duration wait = _wait}) async {
    try {
      final (db, auth) = await _open;
      return await question(db, auth).timeout(wait);
    } on TimeoutException {
      throw const DeskTrouble('ما وصل جواب. تأكد من النت وجرّب كمان مرة');
    } on FirebaseException catch (e) {
      throw DeskTrouble(switch (e.code) {
        'permission-denied' => 'Firebase رفض. يا إما هالحساب مش مسموح إله، يا إما في إصدار ثاني نزل قبل شوي: حدّث الصفحة وجرّب',
        'unavailable' || 'network-request-failed' => 'ما في نت، أو Firebase ما ردّ. جرّب كمان مرة',
        'operation-not-allowed' => 'الدخول بحساب جوجل مش مفعّل لسا بـFirebase Console: Authentication ← Sign-in method ← Google',
        'popup-blocked' => 'المتصفح منع شباك جوجل. اسمح بالنوافذ المنبثقة لهالصفحة وجرّب',
        'popup-closed-by-user' || 'cancelled-popup-request' => 'سكّرت شباك جوجل قبل ما يخلص',
        _ => '${e.message ?? e.code} (${e.code})',
      });
    }
  }

  @override
  Stream<Someone?> get someone async* {
    final (db, auth) = await _open;
    await for (final user in auth.authStateChanges()) {
      if (user == null) {
        yield null;
        continue;
      }
      final card = await _ask((db, _) => db.doc('admins/${user.uid}').get(const GetOptions(source: Source.server)));
      yield Someone(uid: user.uid, name: user.email ?? user.displayName ?? '', owner: card.exists);
    }
  }

  @override
  Future<void> signIn() => _ask(
    (_, auth) => auth.signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'})),
    // As long as it takes to find the password.
    wait: const Duration(minutes: 10),
  );

  @override
  Future<void> signOut() => _ask((_, auth) => auth.signOut());

  @override
  Future<List<Published>> releases() => _ask((db, _) async {
    final last = await db.collection('releases').orderBy('number', descending: true).limit(15).get(const GetOptions(source: Source.server));
    return [
      for (final doc in last.docs)
        if (doc.data() case final j) Published(Release.fromJson(j), note: j['note'] as String, at: (j['at'] as Timestamp?)?.toDate()),
    ];
  });

  @override
  Future<(Release, Map<String, String>)?> release(int number) => _ask((_, _) => _read.release(number));

  @override
  Future<Uint8List?> file(String sha) => _ask((_, _) => _read.file(sha));

  @override
  Future<void> upload(String sha, Uint8List bytes, {required bool isText}) => _ask((db, _) async {
    final place = db.doc('contentFiles/$sha');
    if ((await place.get(const GetOptions(source: Source.server))).exists) return;
    await place.set(isText ? {'text': utf8.decode(bytes)} : {'bytes': Blob(bytes)});
  });

  @override
  Future<void> publish(Release release, {required Map<String, String> texts, required String note}) => _ask(
    (db, auth) => db.doc('releases/${release.number}').set({
      ...release.toJson(),
      'texts': texts,
      'note': note,
      'at': FieldValue.serverTimestamp(),
      'by': auth.currentUser!.uid,
    }),
  );
}
