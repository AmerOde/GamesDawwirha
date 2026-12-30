import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../content/content_file.dart';
import '../content/release/release.dart';
import '../harbouq/engine/content.dart';
import '../harbouq/harbouq_game.dart';
import '../harbouq/make/mixer.dart';
import '../harbouq/scene/place.dart';
import '../harbouq/suspects.dart';

typedef Json = Map<String, dynamic>;

/// All of the content, opened: a release, the app's own, or what is being made
/// out of one of them.
@immutable
class Content {
  const Content({required this.number, required this.app, required this.files, required this.assets, required this.start});

  /// As it was opened.
  factory Content.opened({int number = 0, String app = '1.0.0', required Map<String, Json> files, Map<String, String> assets = const {}}) =>
      Content(number: number, app: app, files: files, assets: assets, start: _markOf(files, assets));

  factory Content.fromJson(Json j) => Content(
    number: j['number'] as int,
    app: j['app'] as String,
    files: Map<String, Json>.from(j['files'] as Map),
    assets: Map<String, String>.from(j['assets'] as Map),
    start: j['start'] as String,
  );

  /// The release it is, or was started from. 0 is the app's own content.
  final int number;

  /// The oldest version of the app that can play it.
  final String app;

  /// Every file by its name, like `trivia_base.json`.
  final Map<String, Json> files;

  /// The pictures and sounds that came with it, by their places
  /// («assets/images/…») and with the [shaOf] each. The app has the others.
  final Map<String, String> assets;

  /// Tells what it was started from, also when that has the same number.
  final String start;

  /// Whether it is as it was opened.
  bool get isUntouched => _markOf(files, assets) == start;

  /// The same for the same content, whatever order its files come in.
  static String _markOf(Map<String, Object> files, Map<String, Object> assets) => shaOf(
    utf8.encode(
      jsonEncode([
        for (final all in [files, assets])
          for (final name in all.keys.toList()..sort()) [name, all[name]],
      ]),
    ),
  );

  Content copyWith({String? app, Map<String, Json>? files, Map<String, String>? assets}) =>
      Content(number: number, app: app ?? this.app, files: files ?? this.files, assets: assets ?? this.assets, start: start);

  Json toJson() => {'number': number, 'app': app, 'files': files, 'assets': assets, 'start': start};

  /// The ids of all that is in it.
  Set<String> get ids => {
    for (final file in files.values)
      for (final place in file.places)
        if (file.at(place)['id'] case final String id) id,
  };
}

/// A place in a content file: an item, a level of a game, or an item in a
/// level. With neither it is the [top], what the file says above its lists.
typedef Place = ({int? level, int? item});

const top = (level: null, item: null);

/// A content file is never changed. These make another one out of it, so there
/// is always a way back.
extension FilePlaces on Json {
  static const _lists = ['items', 'levels'];

  List<Json> _list(String key) => [...?(this[key] as List?)?.cast<Json>()];

  Iterable<Place> get places sync* {
    yield top;
    for (var i = 0; i < _list('items').length; i++) {
      yield (level: null, item: i);
    }
    for (final (l, level) in _list('levels').indexed) {
      yield (level: l, item: null);
      for (var i = 0; i < level._list('items').length; i++) {
        yield (level: l, item: i);
      }
    }
  }

  /// What is said at [place], without the items under it.
  Json at(Place place) => switch (place) {
    (level: final l?, :final item) => item == null ? ({..._list('levels')[l]}..remove('items')) : _list('levels')[l]._list('items')[item],
    (level: null, item: final i?) => _list('items')[i],
    _ => {...this}..removeWhere((key, _) => _lists.contains(key)),
  };

  /// With [value] at [place]. What is under it stays.
  Json put(Place place, Json value) => place == top
      ? {
          ...value,
          for (final key in _lists)
            if (containsKey(key)) key: this[key],
        }
      : _edit(place, (list, i) => list[i] = place.item == null ? {...value, 'items': list[i]['items']} : value);

  /// With [value] in before what is at [place], or at the end of its list.
  Json insert(Place place, Json value) => _edit(place, (list, i) => list.insert(i, value));

  Json without(Place place) => _edit(place, (list, i) => list.removeAt(i));

  /// With what is at [place] so many places further down.
  Json moved(Place place, int by) => _edit(place, (list, i) => list.insert(i + by, list.removeAt(i)));

  Json _edit(Place place, void Function(List<Json> list, int i) change) {
    final (level: l, item: i) = place;
    final key = l == null ? 'items' : 'levels';
    final list = _list(key);
    if (l != null && i != null) {
      list[l] = list[l]._edit((level: null, item: i), change);
    } else {
      change(list, l ?? i!);
    }
    return {...this, key: list};
  }

  /// How many are in the list that [place] is in.
  int among(Place place) => switch (place) {
    (level: final l?, item: _?) => _list('levels')[l]._list('items').length,
    (level: _?, item: null) => _list('levels').length,
    _ => _list('items').length,
  };
}

/// Opens a file somebody brought. Fails when it can't be shown and changed
/// here; whether the game can play it is for the checker to say.
Json openFile(String text) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    final at = e.offset ?? 0;
    throw FormatException('مكتوب غلط بالسطر ${'\n'.allMatches(text.substring(0, at.clamp(0, text.length))).length + 1}');
  }
  bool isList(Object? list) => list is List && list.every((j) => j is Json);
  must(json is Json && (isList(json['items']) || isList(json['levels'])), 'مش ملف محتوى: ما فيه "items" ولا "levels"');
  final file = json as Json;
  must(file._list('levels').every((level) => isList(level['items'])), 'في محطة ما فيها "items"');
  return file;
}

/// What the game knows a file by: the kind of a pack's items, or the game.
String kindOf(String file, [Json item = const {}]) {
  final name = file.split('/').last.replaceFirst('.json', '');
  if (!file.startsWith('harbouq/')) return name.split('_').first;
  // Its items are of all the games, and each says of which.
  return name == HarbouqGame.road.id && item['type'] is String ? item['type'] as String : name;
}

/// A line to know an item by in a list.
String titleOf(Json j) => switch (j) {
  {'start': final String start, 'end': final String end} => '${start.replaceFirst(RegExp(r'[ .…]+$'), '')}… $end',
  {'code': final String code} => '🔐 $code',
  {'clues': List<dynamic> _, 'people': final List<dynamic> all} => '🧵 ${_names(all)}',
  {'asks': final List<dynamic> asks, 'people': final List<dynamic> all} => '👁️ ${_names(all.map((p) => p is Map ? p['who'] : null))}: ${asks.length} أسئلة',
  {'asks': final List<dynamic> asks, 'place': final String place} => '👁️ ${_placeName(place)}: ${asks.length} أسئلة',
  {'diffs': final List<dynamic> diffs, 'place': final String place} => '🦅 ${_placeName(place)}: ${diffs.length} فروقات',
  {'text': final String line} ||
  {'question': final String line} ||
  {'title': final String line} ||
  {'story': final String line} ||
  {'name': final String line} ||
  {'answer': final String line} => line,
  _ => '',
};

String _names(Iterable<Object?> ids) => ids.map((id) => Suspect.values.where((s) => s.id == id).firstOrNull?.name ?? id).join(' و');
String _placeName(String id) => ScenePlace.values.asNameMap()[id]?.title ?? id;

/// A puzzle of the kind [kind] that the app makes up, as hard as [grade] says
/// (see [Mixer]).
Json makeOne(String kind, {required String id, required int grade}) {
  final rnd = Random(), item = Mixer(rnd, const Pools()).make(HarbouqGame.byId(kind)!, grade, id: id, turn: 1 + rnd.nextInt(2));
  return item.toJson();
}

/// The first id after [like] that nobody has: «t124» after «t123».
String nextId(String like, Set<String> taken) {
  final m = RegExp(r'^(.*?)(\d+)$').firstMatch(like);
  final (name, digits) = m == null ? ('${like}_', '1') : (m[1]!, m[2]!);
  for (var n = int.parse(digits) + 1; ; n++) {
    final id = '$name${'$n'.padLeft(digits.length, '0')}';
    if (!taken.contains(id)) return id;
  }
}
