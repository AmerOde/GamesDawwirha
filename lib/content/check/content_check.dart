import 'package:flutter/foundation.dart';

import '../../cases/case_file.dart';
import '../../daily/daily_puzzle.dart';
import '../../harbouq/engine/content.dart';
import '../../harbouq/games/registry.dart';
import '../../harbouq/harbouq_game.dart';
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
    for (final game in gameSpecs.keys) {
      _file('harbouq/${game.id}.json', (file) => _levels(file, game));
    }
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

  void _levels(ContentFile file, HarbouqGame game) {
    if (file.json['game'] case final name? when name != game.id) _say(file.name, null, 'مكتوب جوّاته "game": "$name"، وهذا مش اسمه');
    final ids = <String>{};
    for (final j in file.json.objects('levels')) {
      final HarbouqLevel level;
      try {
        level = HarbouqLevel.fromJson(j);
      } catch (e) {
        _say(file.name, '${j['id']}', _why(e));
        continue;
      }
      if (!ids.add(level.id)) _say(file.name, level.id, 'في مرحلتين بهالاسم');
      _texts(file.name, level.id, 'levels', {...j}..remove('items'));
      final good = _items(file, 'harbouq', level.items, gameSpecs[game]!.parse);
      for (final what in mistakesIn(level, hasAsset: hasAsset)) {
        _say(file.name, level.id, what);
      }
      if (game != HarbouqGame.genius) continue;
      if (level.lives <= 0 || level.lives >= good.length) _say(file.name, level.id, 'القلوب (lives) ${level.lives}، ولازم تكون أقل من التحديات');
      if (level.hintBudget == null) _say(file.name, level.id, 'مش مكتوب كم تلميح فيها (hintBudget)');
      if ({for (final item in level.items) item['type']}.length < 2) _say(file.name, level.id, 'كل تحدياتها من نفس اللعبة');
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
