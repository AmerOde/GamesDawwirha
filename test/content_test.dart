import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/game/models.dart';

/// The app's own content files, some of them changed.
class Files extends CachingAssetBundle {
  Files([this.changed = const {}]);
  final Map<String, String> changed;

  @override
  Future<ByteData> load(String key) async {
    final file = File(key);
    final text = changed[key] ?? (file.existsSync() ? file.readAsStringSync() : throw FlutterError('Unable to load asset: "$key".'));
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}

class Errors implements TelemetrySink {
  final where = <String?>[];

  @override
  void error(Object error, StackTrace? stack, {required bool fatal, String? where}) => this.where.add(where);

  @override
  void event(String name, Map<String, Object> params) {}
}

void main() {
  late Errors errors;
  setUp(() => Telemetry.plug(errors = Errors()));
  tearDown(Telemetry.unplug);

  const dir = 'assets/content';
  List<dynamic> itemsOf(String file) => (jsonDecode(File('$dir/$file').readAsStringSync()) as Map<String, dynamic>)['items'] as List;

  /// [file] with [spoil] done to its fourth item.
  String spoiled(String file, void Function(Map<String, dynamic> item) spoil) {
    final j = jsonDecode(File('$dir/$file').readAsStringSync()) as Map<String, dynamic>;
    spoil((j['items'] as List)[3] as Map<String, dynamic>);
    return jsonEncode(j);
  }

  test('every item in the files is in the game', () async {
    final bank = await QuestionBank.loadBundled(Files());
    expect(errors.where, isEmpty);
    int inFiles(String kind) => [
      for (final pack in ContentPack.values)
        if (File('$dir/${kind}_${pack.name}.json').existsSync()) itemsOf('${kind}_${pack.name}.json').length,
    ].fold(0, (a, b) => a + b);
    for (final (kind, items) in [
      ('trivia', bank.trivia),
      ('who', bank.who),
      ('act', bank.words),
      ('proverbs', bank.proverbs),
      ('dares', bank.dares),
      ('dialects', bank.dialects),
    ]) {
      expect(items.length, inFiles(kind), reason: kind);
      expect(items, isNotEmpty, reason: kind);
    }
  });

  for (final file in [
    'trivia_base.json',
    'trivia_ramadan.json',
    'who_base.json',
    'act_base.json',
    'proverbs_base.json',
    'dares_base.json',
    'dialects_base.json',
  ]) {
    test('$file: one bad item is left out and reported, the rest play', () async {
      final whole = await QuestionBank.loadBundled(Files());
      final bank = await QuestionBank.loadBundled(Files({'$dir/$file': spoiled(file, (item) => item.remove(item.containsKey('start') ? 'start' : 'text'))}));
      int size(QuestionBank b) => b.trivia.length + b.who.length + b.words.length + b.proverbs.length + b.dares.length + b.dialects.length;
      expect(size(bank), size(whole) - 1);
      expect(errors.where, ['$file item 4']);
    });
  }

  test('a choice that is not text is found when loading, not in the middle of a game', () async {
    const file = 'trivia_base.json';
    final bank = await QuestionBank.loadBundled(Files({'$dir/$file': spoiled(file, (item) => (item['wrong'] as List)[1] = 7)}));
    expect(errors.where, ['$file item 4']);
    for (final q in bank.trivia) {
      expect(q.wrong.join(), isNotEmpty);
    }
  });

  test('a pack file that is broken leaves its pack out and is reported', () async {
    final bank = await QuestionBank.loadBundled(Files({'$dir/trivia_ramadan.json': '<!DOCTYPE html>'}));
    expect(errors.where, ['trivia_ramadan.json']);
    expect(bank.trivia.where((q) => q.pack == ContentPack.ramadan), isEmpty);
    expect(bank.trivia.where((q) => q.pack == ContentPack.base), isNotEmpty);
  });

  test('family mode deals only what is family-safe', () {
    TriviaItem q(String id, {required bool safe}) =>
        TriviaItem(id: id, category: 'geo', text: id, answer: 'a', wrong: const ['b', 'c', 'd'], familySafe: safe, pack: ContentPack.base);
    final items = [for (var i = 0; i < 10; i++) q('q$i', safe: i.isEven)];
    final all = QuestionBank.deckFor(items, const GameSettings(), Random(1));
    final family = QuestionBank.deckFor(items, const GameSettings(familyMode: true), Random(1));
    expect(all.size, 10);
    expect({for (var i = 0; i < 5; i++) family.draw().id}, {'q0', 'q2', 'q4', 'q6', 'q8'});
  });
}
