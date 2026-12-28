import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../core/version.dart';
import '../content_file.dart';

/// How the content files are written. This version of the app reads them one
/// way, and passes over a release that is written in another.
const contentFormat = 1;

/// All of the content as it went out one day, under a number. It never changes:
/// what was wrong in one is put right in the next, and to go back is to play
/// an older one again.
@immutable
class Release {
  const Release({required this.number, required this.files, this.format = contentFormat, this.app = '0'});

  factory Release.fromJson(Map<String, dynamic> j) {
    final app = j.text('app'), files = Map<String, String>.from(j['files'] as Map);
    olderThan(app); // Throws when it isn't a version.
    must(files.isNotEmpty, 'إصدار بدون ملفات');
    for (final MapEntry(key: path, value: sha) in files.entries) {
      must(_place.hasMatch(path) && _sha.hasMatch(sha), 'ملف غريب بالإصدار: $path');
    }
    return Release(number: j['number'] as int, format: j['format'] as int, app: app, files: files);
  }

  /// All that is content. The rest of the app only changes with an update.
  static final _place = RegExp(r'^assets/(content|images|audio)/[\w./-]+$');
  static final _sha = RegExp(r'^[0-9a-f]{64}$');

  final int number;
  final int format;

  /// The oldest version of the app that can play it.
  final String app;

  /// Every file by its place in the app («assets/content/packs.json»), with the
  /// [shaOf] what is in it.
  final Map<String, String> files;

  bool get playsHere => format == contentFormat && !olderThan(app);

  Map<String, dynamic> toJson() => {'number': number, 'format': format, 'app': app, 'files': files};
}

/// What a file is known by, wherever it is.
String shaOf(List<int> bytes) => sha256.convert(bytes).toString();

/// The file [path] the way a release has it. A JSON file goes without the
/// spaces around its parts: how it is laid out makes no difference.
Uint8List packed(String path, Uint8List bytes) => path.endsWith('.json') ? utf8.encode(minified(utf8.decode(bytes))) : bytes;

final _textOrSpace = RegExp(r'"(?:[^"\\]|\\.)*"|\s+');

/// [json] without the spaces between its parts. Nothing else about it changes,
/// so it comes out the same on every platform.
String minified(String json) => json.replaceAllMapped(_textOrSpace, (m) => m[0]!.startsWith('"') ? m[0]! : '');
