import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:majlis/admin/content.dart';
import 'package:majlis/admin/desk.dart';
import 'package:majlis/admin/disk.dart';
import 'package:majlis/content/release/release.dart';

import 'content_helpers.dart';

/// Releases in memory, for a page that is signed in as [who].
class FakeDesk implements Desk {
  FakeDesk({this._who = const Someone(uid: 'owner-uid', name: 'owner@example.com', owner: true)});

  Someone? _who;
  final _changes = StreamController<Someone?>.broadcast();

  /// Who the next sign-in lets in.
  Someone? next = const Someone(uid: 'owner-uid', name: 'owner@example.com', owner: true);

  /// Thrown at whoever wants to put something out.
  DeskTrouble? trouble;

  /// What went out, oldest first.
  final out = <Published>[];
  final texts = <int, Map<String, String>>{};
  final files = <String, Uint8List>{};
  int uploads = 0;

  /// The app's own content, some of it [changed], goes out as [number].
  void put(int number, {Map<String, Json Function(Json file)> changed = const {}}) {
    final all = <String, String>{};
    for (final MapEntry(key: name, value: file) in allContent().entries) {
      final bytes = utf8.encode(jsonEncode((changed[name] ?? (f) => f)(file)));
      files[all['$contentDir/$name'] = shaOf(bytes)] = bytes;
    }
    for (final path in ['assets/audio/dialects', 'assets/images/harbouq/eye', 'assets/images/backgrounds']) {
      for (final file in Directory(path).listSync().whereType<File>()) {
        final bytes = file.readAsBytesSync();
        files[all['$path/${file.uri.pathSegments.last}'] = shaOf(bytes)] = bytes;
      }
    }
    out.add(
      Published(
        Release(number: number, app: '1.0.0', files: all),
        note: 'إصدار $number',
        at: DateTime(2027, 1, number),
      ),
    );
    texts[number] = const {};
  }

  @override
  Stream<Someone?> get someone async* {
    yield _who;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn() async => _changes.add(_who = next);

  @override
  Future<void> signOut() async => _changes.add(_who = null);

  @override
  Future<List<Published>> releases() async => out.reversed.toList();

  @override
  Future<(Release, Map<String, String>)?> release(int number) async => [
    for (final p in out)
      if (p.release.number == number) (p.release, texts[number]!),
  ].firstOrNull;

  @override
  Future<Uint8List?> file(String sha) async => files[sha];

  @override
  Future<void> upload(String sha, Uint8List bytes, {required bool isText}) async {
    if (trouble case final t?) throw t;
    uploads++;
    files[sha] = bytes;
  }

  @override
  Future<void> publish(Release release, {required Map<String, String> texts, required String note}) async {
    if (trouble case final t?) throw t;
    // As it comes back from the database: with its files in another order.
    final json = jsonDecode(jsonEncode(release.toJson())) as Json, files = json['files'] as Json;
    json['files'] = {for (final path in files.keys.toList().reversed) path: files[path]};
    out.add(Published(Release.fromJson(json), note: note, at: DateTime(2027)));
    this.texts[release.number] = texts;
  }
}

/// A computer with [picks] to pick, that keeps what was [saved] on it.
class FakeDisk implements Disk {
  List<(String, Uint8List)> picks = const [];
  final saved = <String, Uint8List>{};

  @override
  Future<List<(String, Uint8List)>> pick() async => picks;

  @override
  void save(String name, Uint8List bytes) => saved[name] = bytes;
}
