import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/games/registry.dart';
import 'package:majlis/harbouq/harbouq_game.dart';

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

  // What a slip of the pen can do to an item so that it can't be played.
  final slips = <(String, String, void Function(Map<String, dynamic>))>[
    ('trivia_base.json', 'no question', (j) => j.remove('text')),
    ('trivia_ramadan.json', 'an empty question', (j) => j['text'] = ' '),
    ('trivia_base.json', 'a choice that is not text', (j) => (j['wrong'] as List)[1] = 7),
    ('trivia_base.json', 'three choices instead of four', (j) => (j['wrong'] as List).removeLast()),
    ('trivia_base.json', 'the right answer among the wrong ones', (j) => (j['wrong'] as List)[1] = j['answer']),
    ('trivia_base.json', 'the same wrong answer twice', (j) => (j['wrong'] as List)[1] = (j['wrong'] as List)[0]),
    ('who_base.json', 'no question', (j) => j.remove('text')),
    ('act_base.json', 'an empty word', (j) => j['text'] = ''),
    ('proverbs_base.json', 'a proverb with no end', (j) => j.remove('end')),
    ('dares_base.json', 'an empty dare', (j) => j['text'] = ''),
    ('dialects_base.json', 'a dialect that is not on the list', (j) => j['dialect'] = 'martian'),
    ('cases_base.json', 'a culprit nobody suspects', (j) => j['culprit'] = 'x'),
    ('cases_base.json', 'a suspect with nothing to say', (j) => ((j['suspects'] as List)[1] as Map).remove('statement')),
    ('cases_base.json', 'no evidence', (j) => j['evidence'] = <Object>[]),
  ];
  for (final (file, what, slip) in slips) {
    test('$file, $what: the item is left out and reported, the rest play', () async {
      Future<int> playable(Files files) async {
        final b = await QuestionBank.loadBundled(files);
        final cases = await loadCases(files);
        return [b.trivia, b.who, b.words, b.proverbs, b.dares, b.dialects, cases].fold<int>(0, (n, items) => n + items.length);
      }

      final whole = await playable(Files());
      expect(errors.where, isEmpty);
      expect(await playable(Files({'$dir/$file': spoiled(file, slip)})), whole - 1);
      expect(errors.where, ['$file item 4']);
    });
  }

  for (final (what, slip) in <(String, void Function(Map<String, dynamic>))>[
    ('four clues', (j) => (j['clues'] as List).removeLast()),
    ('no answer', (j) => j['answer'] = ''),
  ]) {
    test('daily_base.json, $what: its day gets another puzzle, and no other day moves', () async {
      final whole = await loadDailyPuzzles(Files());
      final days = await loadDailyPuzzles(Files({'$dir/daily_base.json': spoiled('daily_base.json', slip)}));
      expect(errors.where, ['daily_base.json item 4']);
      expect(days[3].id, whole[3 + whole.length ~/ 2].id);
      expect([...days.map((p) => p.id)]..removeAt(3), [...whole.map((p) => p.id)]..removeAt(3));
    });
  }

  /// A game's file with [spoil] done to the second challenge of its first level.
  String spoiledGame(HarbouqGame g, void Function(Map<String, dynamic> item) spoil) {
    final j = jsonDecode(File('$dir/harbouq/${g.id}.json').readAsStringSync()) as Map<String, dynamic>;
    spoil((((j['levels'] as List)[0] as Map)['items'] as List)[1] as Map<String, dynamic>);
    return jsonEncode(j);
  }

  for (final (game, what, slip) in <(HarbouqGame, String, void Function(Map<String, dynamic>))>[
    (HarbouqGame.liar, 'a liar who says nothing', (j) => j['liar'] = 'abu_x'),
    (HarbouqGame.trick, 'an answer that is not an option', (j) => j['answer'] = 'x'),
    (HarbouqGame.memory, 'the same picture twice', (j) => (j['pictures'] as List)[1] = (j['pictures'] as List)[0]),
    (HarbouqGame.missing, 'a missing thing that was never there', (j) => j['missing'] = 'x'),
    (HarbouqGame.connect, 'a thing with two partners', (j) => (j['pairs'] as List)[1] = (j['pairs'] as List)[0]),
    (HarbouqGame.eagleEye, 'a difference in a thing that is not there', (j) => ((j['diffs'] as List)[0] as Map)['i'] = 99),
    (HarbouqGame.genius, 'a game nobody knows', (j) => j['type'] = 'x'),
  ]) {
    test('${game.id}, $what: the challenge is left out and reported, its level still plays', () async {
      final whole = await loadHarbouqLevels(Files(), game);
      final levels = await loadHarbouqLevels(Files({'$dir/harbouq/${game.id}.json': spoiledGame(game, slip)}), game);
      expect(errors.where, ['harbouq/${game.id}.json «${whole.first.title}» item 2']);
      expect([for (final l in levels) l.items.length], [whole.first.items.length - 1, for (final l in whole.skip(1)) l.items.length]);
      for (final l in levels) {
        l.items.forEach(gameSpecs[game]!.parse);
      }
    });
  }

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
