import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/road/road.dart';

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

  test('all the files are on their way at once: a browser has to wait for each of them', () async {
    final files = SlowFiles();
    await QuestionBank.loadBundled(files);
    expect(files.most, contentFiles().where((name) => ContentKind.values.any((kind) => name.startsWith('${kind.file}_'))).length);
  });

  test('a number is written 1 2 3, whichever keyboard it comes from', () async {
    final files = Files({
      '$dir/trivia_base.json': spoiled(
        'trivia_base.json',
        (j) => j
          ..['text'] = 'كم صار عمره سنة ١٩٨٥؟'
          ..['answer'] = '٢٠'
          ..['wrong'] = ['٥٪', '٢٫٥', '١٬٠٠٠']
          ..['fact'] = 'غلبوهم ٣-١.',
      ),
    });
    final q = (await QuestionBank.loadBundled(files)).of(ContentKind.trivia)[3];
    expect((q.text, q.answer, q.wrong.join(' '), q.fact), ('كم صار عمره سنة 1985؟', '20', '5% 2.5 1,000', 'غلبوهم 3-1.'));
    expect(plain('سنة ١٩٨٥'), plain('سنة 1985'));
    expect([
      for (final MapEntry(key: name, value: json) in allContent().entries)
        if (jsonEncode(json) case final all when ourDigits(all) != all) name,
    ], isEmpty);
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
    ('who_youth.json', 'no word on whether it fits the family', (j) => j.remove('family')),
    ('dares_base.json', 'a dare that does not fit the family', (j) => j['family'] = false),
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

  for (final (file, what, slip) in <(String, String, void Function(Map<String, dynamic>))>[
    ('liar', 'a liar who says nothing', (j) => j['liar'] = 'abu_x'),
    ('liar', 'the same one twice', (j) => ((j['suspects'] as List)[1] as Map)['who'] = ((j['suspects'] as List)[0] as Map)['who']),
    ('cipher', 'nothing to find out', (j) => j['given'] = (j['text'] as String).replaceAll(' ', '')),
    ('cipher', 'no word on what it means', (j) => j.remove('meaning')),
  ]) {
    test('harbouq/$file.json, $what: it is left out and reported, the rest play', () async {
      Future<int> playable(Files files) async {
        final pools = await Pools.load(files);
        return pools.ciphers.length + pools.stories.length;
      }

      final whole = await playable(Files());
      expect(errors.where, isEmpty);
      expect(await playable(Files({'$dir/harbouq/$file.json': spoiled('harbouq/$file.json', slip)})), whole - 1);
      expect(errors.where, ['harbouq/$file.json item 4']);
    });
  }

  /// The road with [spoil] done to its files.
  Future<Road> spoiledRoad(void Function(List<Map<String, dynamic>> stops, List<Map<String, dynamic>> chapters) spoil) async {
    final road = contentFile('harbouq/road.json').json, chapters = contentFile('harbouq/chapters.json').json;
    final stops = road.objects('levels'), all = chapters.objects('items');
    spoil(stops, all);
    road['levels'] = stops;
    chapters['items'] = all;
    return Road.load(Files({'$dir/harbouq/road.json': jsonEncode(road), '$dir/harbouq/chapters.json': jsonEncode(chapters)}));
  }

  /// The first challenge of [type] on the road, whose stop has others as well.
  (Map<String, dynamic> stop, int item) first(List<Map<String, dynamic>> stops, String type) {
    for (final s in stops) {
      final items = s.objects('items'), i = items.indexWhere((j) => j['type'] == type);
      if (i >= 0 && items.length > 1) return (s, i);
    }
    throw StateError('no $type');
  }

  for (final (type, what, slip) in <(String, String, void Function(Map<String, dynamic>))>[
    ('eagle_eye', 'a difference in a thing that is not there', (j) => ((j['diffs'] as List)[0] as Map)['i'] = 99),
    ('eagle_eye', 'a place nobody knows', (j) => j['place'] = 'moon'),
    ('witness', 'a question about somebody who was not there', (j) => (j['asks'] as List)[0] = {'ask': 'what', 'who': 'nobody', 'options': <Object>[]}),
    ('safe', 'tries that leave more than one combination', (j) => j['tries'] = (j['tries'] as List).take(1).toList()),
    ('cipher', 'no sentence', (j) => j['text'] = ''),
    ('threads', 'clues that leave more than one way', (j) => j['clues'] = <Object>[]),
    ('liar', 'a liar who says nothing', (j) => j['liar'] = 'abu_x'),
    ('safe', 'a game nobody knows', (j) => j['type'] = 'x'),
  ]) {
    test('the road, $type with $what: the challenge is left out and reported, its stop still plays', () async {
      final whole = await Road.load(Files());
      expect(errors.where, isEmpty);
      late final String id;
      late final int place;
      final road = await spoiledRoad((stops, _) {
        final (stop, i) = first(stops, type);
        (id, place) = (stop['id'] as String, i);
        slip(stop.objects('items')[i]);
      });
      expect(errors.where, ['harbouq/road.json $id item ${place + 1}']);
      expect([for (final s in road.stops) (s.id, s.items.length)], [for (final s in whole.stops) (s.id, s.items.length - (s.id == id ? 1 : 0))]);
    });
  }

  test('a stop that is broken or has the name of another is left out, and the rest count on from one', () async {
    final road = await spoiledRoad((stops, _) {
      stops[0].remove('title');
      stops[2]['id'] = 'majlis_2';
      stops[4]['items'] = <Object>[];
    });
    expect(
      [for (final s in road.chapters.first.stops) (s.number, s.id)],
      [(1, 'majlis_2'), (2, 'majlis_4'), (3, 'majlis_6'), (4, 'majlis_7'), (5, 'majlis_8')],
    );
    expect(errors.where, ['harbouq/road.json item 1', 'harbouq/road.json item 3', 'harbouq/road.json item 5']);
    expect((road.byId('majlis_1'), road.after('majlis_2')!.id, road.before('hara_1')!.id), (null, 'majlis_4', 'majlis_8'));
  });

  test('a chapter that is broken, or has no stops, is left out with its stops', () async {
    final road = await spoiledRoad((stops, chapters) {
      chapters[1].remove('treasure');
      stops.removeWhere((s) => s['chapter'] == 'barr');
    });
    expect([for (final c in road.chapters) c.id], ['majlis', 'madina', 'bayt', 'masrah']);
    expect([for (final c in road.chapters) c.number], [1, 2, 3, 4]);
    expect(errors.where, ['harbouq/chapters.json item 2', 'harbouq/chapters.json item 3']);
    expect(road.after('majlis_8')!.id, 'madina_1');
  });

  test('a road with nothing on it is an error, not an empty screen', () {
    expect(spoiledRoad((stops, _) => stops.clear()), throwsA(isA<FormatException>()));
  });

  test('a pack file that is broken leaves its pack out and is reported', () async {
    final bank = await QuestionBank.loadBundled(Files({'$dir/trivia_ramadan.json': '<!DOCTYPE html>'}));
    expect(errors.where, ['trivia_ramadan.json']);
    final packs = {for (final q in bank.of(ContentKind.trivia)) q.pack};
    expect(packs, isNot(contains('ramadan')));
    expect(packs, containsAll(['base', 'family']));
  });
}
