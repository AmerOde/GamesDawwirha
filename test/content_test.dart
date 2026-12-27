import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/games/registry.dart';
import 'package:majlis/harbouq/harbouq_game.dart';

import 'content_helpers.dart';

void main() {
  late Errors errors;
  setUp(() => Telemetry.plug(errors = Errors()));
  tearDown(Telemetry.unplug);

  const dir = contentDir;

  /// [file] with [spoil] done to its fourth item.
  String spoiled(String file, void Function(Map<String, dynamic> item) spoil) {
    final j = contentFile(file).json;
    spoil((j['items'] as List)[3] as Map<String, dynamic>);
    return jsonEncode(j);
  }

  test('every item in the files is in the game', () async {
    final bank = await QuestionBank.loadBundled(Files());
    expect(errors.where, isEmpty);
    for (final kind in ContentKind.values) {
      final ids = [
        for (final name in contentFiles())
          if (name.startsWith('${kind.file}_'))
            for (final j in contentFile(name).json.objects('items')) j['id'],
      ];
      expect(ids, isNotEmpty, reason: kind.file);
      expect([for (final i in bank.of(kind)) i.id], unorderedEquals(ids), reason: kind.file);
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
        return [for (final kind in ContentKind.values) b.of(kind), cases].fold<int>(0, (n, items) => n + items.length);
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
    final j = contentFile('harbouq/${g.id}.json').json;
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
      expect(errors.where, ['harbouq/${game.id}.json lv1 item 2']);
      expect([for (final l in levels) l.items.length], [whole.first.items.length - 1, for (final l in whole.skip(1)) l.items.length]);
      for (final l in levels) {
        l.items.forEach(gameSpecs[game]!.parse);
      }
    });
  }

  test('a level that is broken or has the name of another is left out, and the rest count on from one', () async {
    final j = contentFile('harbouq/liar.json').json;
    final [first, second, third] = j.objects('levels');
    final levels = await loadHarbouqLevels(
      Files({
        '$dir/harbouq/liar.json': jsonEncode({
          'levels': [
            {...first}..remove('id'),
            {...third, 'id': 'new'},
            {...second, 'id': 'new'},
            {...second, 'items': <Object>[]},
            first,
          ],
        }),
      }),
      HarbouqGame.liar,
    );
    expect([for (final l in levels) (l.number, l.id, l.title)], [(1, 'new', third['title']), (2, 'lv1', first['title'])]);
    expect(errors.where, ['harbouq/liar.json item 1', 'harbouq/liar.json item 3', 'harbouq/liar.json item 4']);
    expect((levels.byId('lv1')!.number, levels.byId('lv9'), levels.after('new')!.id, levels.after('lv1'), levels.after('lv9')), (2, null, 'lv1', null, null));
  });

  test('a pack file that is broken leaves its pack out and is reported', () async {
    final bank = await QuestionBank.loadBundled(Files({'$dir/trivia_ramadan.json': '<!DOCTYPE html>'}));
    expect(errors.where, ['trivia_ramadan.json']);
    final packs = {for (final q in bank.of(ContentKind.trivia)) q.pack};
    expect(packs, isNot(contains('ramadan')));
    expect(packs, containsAll(['base', 'family']));
  });

  group('the cards of the packs', () {
    Map<String, dynamic> card(String id, {String state = 'on', List<String> has = const ['trivia']}) => {
      'id': id,
      'name': id,
      'emoji': '🎲',
      'state': state,
      'has': has,
      'line': 'hi',
    };
    Files withCards(List<Map<String, dynamic>> cards, [Map<String, String?> more = const {}]) => Files({
      '$dir/packs.json': jsonEncode({'items': cards}),
      ...more,
    });
    final base = card('base', has: [for (final kind in ContentKind.values) kind.file]);

    test('are shown in their order: on, locked, or not at all', () async {
      final packs = await loadPacks(
        withCards([card('ramadan'), card('travel', state: 'soon'), base, card('camping', state: 'hidden'), card('moon', state: 'orbiting')]),
      );
      expect([for (final p in packs) (p.id, p.on)], [('ramadan', true), ('travel', false), ('base', true)]);
      expect(errors.where, isEmpty);
    });

    test('one that is broken, or there twice, is left out and reported', () async {
      final packs = await loadPacks(withCards([base, card('ramadan')..remove('line'), card('youth'), card('youth')]));
      expect([for (final p in packs) p.id], ['base', 'youth']);
      expect(errors.where, ['packs.json item 2', 'packs.json item 4']);
    });

    test('without the base one there is no game', () async {
      for (final cards in [
        [card('ramadan')],
        [card('base', state: 'soon')],
        [card('base')..remove('has')],
      ]) {
        await expectLater(loadPacks(withCards(cards)), throwsFormatException);
      }
    });

    test('say which files are read, and one that is not there is reported', () async {
      final bank = await QuestionBank.loadBundled(
        withCards([
          base,
          card('ramadan', has: ['who', 'proverbs']),
        ]),
      );
      Set<String> packs(ContentKind kind) => {for (final i in bank.of(kind)) i.pack};
      expect(packs(ContentKind.trivia), {'base'});
      expect(packs(ContentKind.who), {'base', 'ramadan'});
      expect(packs(ContentKind.proverbs), {'base'});
      expect(errors.where, ['proverbs_ramadan.json']);
    });

    test('a سهرة starts without the dialects, but not without its questions', () async {
      final bank = await QuestionBank.loadBundled(withCards([base], {'$dir/dialects_base.json': null}));
      expect(bank.of(ContentKind.dialects), isEmpty);
      expect(errors.where, ['dialects_base.json']);
      await expectLater(QuestionBank.loadBundled(withCards([base], {'$dir/who_base.json': null})), throwsFlutterError);
    });

    test('their order changes nothing in what is dealt', () async {
      Future<List<String>> dealt(List<Map<String, dynamic>> cards) async {
        final bank = await QuestionBank.loadBundled(withCards(cards));
        return [for (final q in ContentKind.trivia.deckFrom(bank, pack: 'family', rnd: Random(4)).drawMany(60)) q.id];
      }

      expect(await dealt([card('family'), card('youth'), base]), await dealt([base, card('youth'), card('family')]));
    });

    test('a pack that is locked or gone hands over to the base one', () async {
      final packs = await loadPacks(withCards([card('travel', state: 'soon'), base, card('ramadan')]));
      expect(
        [
          for (final id in ['ramadan', 'base', 'travel', 'space']) packToPlay(packs, id).id,
        ],
        ['ramadan', 'base', 'base', 'base'],
      );
    });
  });

  test('family mode deals only what is family-safe', () {
    TriviaItem q(String id, {required bool safe}) =>
        TriviaItem(id: id, category: 'geo', text: id, answer: 'a', wrong: const ['b', 'c', 'd'], familySafe: safe, pack: 'base');
    final items = [for (var i = 0; i < 10; i++) q('q$i', safe: i.isEven)];
    final all = QuestionBank.deckFor(items, rnd: Random(1));
    final family = QuestionBank.deckFor(items, familyOnly: true, rnd: Random(1));
    expect(all.size, 10);
    expect({for (var i = 0; i < 5; i++) family.draw().id}, {'q0', 'q2', 'q4', 'q6', 'q8'});
  });
}
