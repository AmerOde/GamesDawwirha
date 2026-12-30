import 'package:flutter/foundation.dart';

import '../../cases/case_file.dart';
import '../../daily/daily_puzzle.dart';
import '../../harbouq/engine/content.dart';
import '../../harbouq/games/mix.dart';
import '../../harbouq/road/road.dart';
import '../content_file.dart';
import '../packs.dart';
import '../question_bank.dart';
import 'rules.dart';

/// A mistake in the content, said to whoever wrote it.
@immutable
class Mistake {
  const Mistake(this.file, this.item, this.what);

  /// As in [ContentFile.name].
  final String file;

  /// The id of the item it is in, or its place in the file when it has none.
  /// Null when it is about the whole file.
  final String? item;
  final String what;

  @override
  String toString() => '$file${item == null ? '' : ' ($item)'}: $what';
}

/// All the mistakes in [files], which are all of the content together, each
/// file by its name. [hasAsset] says whether the app has a picture or a sound.
///
/// This is for whoever writes the content, before anyone plays it: the tests
/// run it over the app's own files on every push. The game itself asks for
/// less. It plays whatever it can, and leaves out only what it can't.
List<Mistake> checkContent(Map<String, Map<String, dynamic>> files, {required bool Function(String path) hasAsset}) =>
    (_Check(files, hasAsset)..all()).mistakes;

class _Check {
  _Check(this.files, this.hasAsset);
  final Map<String, Map<String, dynamic>> files;
  final bool Function(String path) hasAsset;

  final mistakes = <Mistake>[];
  final _read = <String>{};

  /// Where each id and each saying was first.
  final _ids = <String, String>{}, _sayings = <String, String>{};

  void _say(String file, String? item, String what) => mistakes.add(Mistake(file, item, what));

  void all() {
    final cards = <ContentPack>[];
    _file('packs.json', (file) {
      cards.addAll(_items(file, 'packs', file.json['items'], ContentPack.fromJson));
      (file.json['items'] as List).whereType<Map<String, dynamic>>().forEach(_card);
    });
    final playable = cards.where((p) => p.opens);
    if (!playable.any((p) => p.id == ContentPack.baseId)) _say('packs.json', null, 'ما في باقة أساسية (base)');
    for (final pack in playable) {
      for (final name in pack.has) {
        final kind = ContentKind.values.where((k) => k.file == name).firstOrNull;
        if (kind == null) {
          _say('packs.json', pack.id, 'ما في فقرة اسمها "$name"');
        } else {
          _file('${name}_${pack.id}.json', (file) => _items(file, name, file.json['items'], kind.reader(file, pack.id)));
        }
      }
    }
    _file('cases_base.json', (file) => _items(file, 'cases', file.json['items'], CaseFile.fromJson));
    _file('daily_base.json', (file) => _items(file, 'daily', file.json['items'], DailyPuzzle.fromJson));
    for (final game in Pools.games) {
      _file('harbouq/${game.id}.json', (file) => _items(file, 'harbouq', file.json['items'], gameSpecs[game]!.parse));
    }
    final chapters = <Chapter>[];
    _file('harbouq/chapters.json', (file) => chapters.addAll(_items(file, 'chapters', file.json['items'], Chapter.fromJson)));
    _file('harbouq/road.json', (file) => _road(file, {for (final c in chapters) c.id}));
    for (final name in files.keys.where((name) => !_read.contains(name))) {
      _say(name, null, 'ما في شي باللعبة بيقرا هالملف. إذا كان لباقة، اكتبه بكرتها بـpacks.json');
    }
  }

  /// What is on the card [j] of a pack that the game would only pass over: a
  /// misspelled "from" would open the pack right away.
  void _card(Map<String, dynamic> j) {
    void say(String what) => _say('packs.json', '${j['id']}', what);
    for (final key in j.keys) {
      if (!ContentPack.fields.contains(key)) say('ما في شي بكرت الباقة اسمه "$key"');
      if (j['id'] == ContentPack.baseId && ContentPack.limits.contains(key)) say('الباقة الأساسية لازم تكون للكل ودايماً، فما بيزبط فيها "$key"');
    }
    final access = j['access'] ?? 'free';
    if (access != 'free' && access != 'paid') say('"access" لازم يكون free أو paid، مش "$access"');
    if (access == 'paid' && j['has'] != null) say('باقة مدفوعة: لا تكتب "has" ولا تحطّ أسئلتها هون، لأن أي حدا بيقدر يقرا هالملفات');
  }

  /// Checks the file [name], which has to be there.
  void _file(String name, void Function(ContentFile file) check) {
    _read.add(name);
    final json = files[name];
    if (json == null) return _say(name, null, 'الملف مش موجود');
    final pack = json['pack'];
    if (pack != null && !name.endsWith('_$pack.json')) _say(name, null, 'مكتوب جوّاته "pack": "$pack"، وهذا مش اسمه');
    try {
      check(ContentFile(name, json));
    } catch (e) {
      _say(name, null, _why(e));
    }
  }

  /// Checks a list of items by [parse], the game's own reader, and by the
  /// [mistakesIn] each. Returns those that can be played.
  List<T> _items<T extends Object>(ContentFile file, String kind, Object? items, T Function(Map<String, dynamic>) parse) {
    // The phone remembers what a سهرة played by the ids alone, whatever the
    // round or the pack.
    final among = ContentKind.values.any((k) => k.file == kind) ? 'سهرة' : file.name;
    final good = <T>[];
    for (final (i, j) in (items! as List).indexed) {
      final id = j is Map && j['id'] is String ? j['id'] as String : 'رقم ${i + 1}';
      _texts(file.name, id, kind, j);
      _once(_ids, '$among $id', file.name, id, 'الـid مستخدم كمان');
      try {
        good.add(parse(j as Map<String, dynamic>));
      } catch (e) {
        _say(file.name, id, _why(e));
        continue;
      }
      if (sayingOf(good.last) case final saying?) _once(_sayings, '$kind ${plain(saying)}', file.name, id, 'نفس النص مكتوب كمان');
      for (final what in mistakesIn(good.last, hasAsset: hasAsset)) {
        _say(file.name, id, what);
      }
    }
    return good;
  }

  /// The stops of the road, which belong to one of these [chapters] each.
  void _road(ContentFile file, Set<String> chapters) {
    final stops = <String, List<HarbouqLevel>>{}, ids = <String>{};
    for (final j in file.json.objects('levels')) {
      void say(String what) => _say(file.name, '${j['id']}', what);
      final good = _items(file, 'harbouq', j['items'], MixItem.fromJson);
      final HarbouqLevel stop;
      try {
        stop = HarbouqLevel.fromJson(j, items: good);
      } catch (e) {
        say(_why(e));
        continue;
      }
      if (!ids.add(stop.id)) say('في محطتين بهالاسم');
      if (!chapters.contains(stop.chapter)) say('ما في فصل اسمه "${stop.chapter}"');
      stops.putIfAbsent(stop.chapter!, () => []).add(stop);
      _texts(file.name, stop.id, 'levels', {...j}..remove('items'));
      mistakesIn(stop, hasAsset: hasAsset).forEach(say);
      if (good.isEmpty) say('ولا تحدي بهالمحطة بينلعب');
      if (stop.lives > good.length) say('القلوب (lives) ${stop.lives}، وهي أكثر من التحديات');
    }
    for (final chapter in chapters) {
      final here = stops[chapter] ?? const [];
      if (here.isEmpty) _say(file.name, null, 'الفصل "$chapter" ما فيه ولا محطة');
      for (final (i, stop) in here.indexed) {
        if (stop.boss != (i == here.length - 1)) _say(file.name, stop.id, 'محطة النهاية (boss) لازم تكون آخر وحدة بالفصل، ووحدة بس');
      }
    }
  }

  void _texts(String file, String id, String kind, Object? json) {
    for (final (field, text) in textsIn(json)) {
      if (text != text.trim() || text.contains('  ')) _say(file, id, 'في مسافة زيادة بـ"$field"');
      if (textLimits[kind]?[field] case final most? when text.length > most) _say(file, id, '"$field" طويل: ${text.length} حرف، والحد $most');
    }
  }

  void _once(Map<String, String> seen, String key, String file, String id, String what) {
    if (seen[key] case final other?) return _say(file, id, '$what بـ$other');
    seen[key] = '$file ($id)';
  }

  static String _why(Object e) => e is FormatException ? e.message : 'في خانة نوعها غلط، مثلاً نص مكان رقم ($e)';
}
