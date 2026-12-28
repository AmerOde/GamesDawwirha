import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/firebase_start.dart';
import 'content_control.dart';
import 'release.dart';

/// The releases in Firestore. Anyone may read them, so nobody has to sign in.
/// A phone reads a release once, and of its files only those it doesn't have.
class FirestoreReleases implements ReleaseSource {
  Future<Map<String, dynamic>?> _read(String path) async {
    await FirebaseStart.ready();
    final found = await FirebaseStart.db.doc(path).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 40));
    return found.data();
  }

  @override
  Future<(Release, Map<String, String>)?> release(int number) async {
    final j = await _read('releases/$number');
    return j == null ? null : (Release.fromJson(j), Map<String, String>.from(j['texts'] as Map? ?? const {}));
  }

  @override
  Future<Uint8List?> file(String sha) async => switch (await _read('contentFiles/$sha')) {
    {'text': final String text} => utf8.encode(text),
    {'bytes': final Blob blob} => blob.bytes,
    _ => null,
  };
}
