import 'dart:convert';

import 'package:flutter/services.dart';

import 'release.dart';
import 'shelf.dart';

/// The file [path] of a release, which is known by [sha]: from the [shelf],
/// from the [texts] that came along with the release, from the app when it has
/// the same one, or else by [ask]ing for it. After that it is on the shelf.
Future<Uint8List> obtain(
  String path,
  String sha, {
  required Shelf shelf,
  Map<String, String> texts = const {},
  required Future<Uint8List?> Function(String sha) ask,
}) async {
  if (await shelf.read(sha) case final bytes? when shaOf(bytes) == sha) return bytes;
  final text = texts[sha];
  final bytes = text != null ? utf8.encode(text) : await _own(path, sha) ?? await ask(sha);
  if (bytes == null) throw StateError('$path is missing');
  if (shaOf(bytes) != sha) throw StateError('$path is not what it should be');
  await shelf.write(sha, bytes);
  return bytes;
}

/// The app's own file [path], when that is the same one.
Future<Uint8List?> _own(String path, String sha) async {
  try {
    final bytes = packed(path, Uint8List.sublistView(await rootBundle.load(path)));
    return shaOf(bytes) == sha ? bytes : null;
  } catch (_) {
    return null; // The app doesn't have it.
  }
}
