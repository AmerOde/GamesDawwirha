import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/telemetry.dart';
import '../core/times.dart';

/// One of the files under assets/content/, opened: the only way the game reads
/// its questions, puzzles, cases and levels.
///
/// Each item is read by itself and must have what it takes to be played (its
/// `fromJson` says what that is, with [must] and the readers in [ItemJson]).
/// One that doesn't is left out and reported, and the rest of the file still
/// plays. Finer checks, for whoever writes the content, are in
/// check/content_check.dart.
class ContentFile {
  const ContentFile(this.name, this.json);

  /// As it is under assets/content/, e.g. `trivia_ramadan.json`.
  final String name;
  final Map<String, dynamic> json;

  /// Throws when the file is not there, or is not a content file (on the web a
  /// missing file can come back as an HTML page). Never through the bundle's
  /// cache: it would remember a failed load, and trying again would never help.
  static Future<ContentFile> read(AssetBundle bundle, String name) async =>
      ContentFile(name, jsonDecode(await bundle.loadString('assets/content/$name', cache: false)) as Map<String, dynamic>);

  /// The items under [key], without the ones that can't be played.
  List<T> list<T extends Object>(String key, T Function(Map<String, dynamic>) parse) => each(key, parse).nonNulls.toList();

  /// The items under [key] in their places, null where one can't be played.
  List<T?> each<T extends Object>(String key, T Function(Map<String, dynamic>) parse) => readEach(json[key] as List, parse, where: '$name item');

  /// The same for a list inside an item; [where] tells a report where it was.
  static List<T?> readEach<T extends Object>(List<Object?> items, T Function(Map<String, dynamic>) parse, {required String where}) => [
    for (final (i, j) in items.indexed) _readOne(j, parse, '$where ${i + 1}'),
  ];

  static T? _readOne<T extends Object>(Object? j, T Function(Map<String, dynamic>) parse, String where) {
    try {
      return parse(j as Map<String, dynamic>);
    } catch (e, st) {
      Telemetry.error(e, st, where: where);
      return null;
    }
  }
}

/// Without this an item can't be played: it is left out, and [otherwise] says
/// why, in Arabic for whoever wrote it.
void must(bool ok, String otherwise) {
  if (!ok) throw FormatException(otherwise);
}

/// [text] with its numbers written 1 2 3, as in the rest of the game. An Arabic
/// keyboard writes ١ ٢ ٣, and «1985» in one question next to «١٩٧٥» in the next
/// one looks like two games.
String ourDigits(String text) => text.replaceAllMapped(_theirDigits, (m) => '0123456789%.,'[m[0]!.codeUnitAt(0) - 0x660]);

/// The digits and, right after them, the signs for percent, decimals and
/// thousands.
final _theirDigits = RegExp('[\u0660-\u066C]');

/// [text] without what may change between two spellings of it, to tell whether
/// two texts say the same.
String plain(String text) => ourDigits(text)
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

/// Reads an item's fields as they have to be. (`as String` alone would let an
/// empty question through, and a list's `cast` only fails later, in the middle
/// of a game.)
extension ItemJson on Map<String, dynamic> {
  /// A text that says something.
  String text(String key) {
    final v = this[key];
    must(v is String && v.trim().isNotEmpty, '"$key" ناقص أو فاضي');
    return ourDigits(v as String);
  }

  /// Texts that all say something, and no two of them the same.
  List<String> texts(String key) {
    final all = _listOf<String>(key).map(ourDigits).toList();
    must(all.every((t) => t.trim().isNotEmpty), 'في نص فاضي بـ"$key"');
    must(all.toSet().length == all.length, 'نفس النص مكتوب مرتين بـ"$key"');
    return all;
  }

  /// The objects in a list.
  List<Map<String, dynamic>> objects(String key) => _listOf(key);

  List<T> _listOf<T>(String key) {
    final v = this[key];
    must(v is List && v.every((one) => one is T), '"$key" ناقص أو مش مكتوب صح');
    return List<T>.from(v as List);
  }

  /// A moment (see [momentOf]), when there is one.
  DateTime? moment(String key) {
    if (this[key] == null) return null;
    try {
      return momentOf(this[key]);
    } on FormatException catch (e) {
      throw FormatException('"$key": ${e.message}');
    }
  }
}
