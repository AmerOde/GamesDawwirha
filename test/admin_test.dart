import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/admin/changes.dart';
import 'package:majlis/admin/content.dart';
import 'package:majlis/admin/desk.dart';
import 'package:majlis/admin/fields.dart';
import 'package:majlis/admin/form.dart';
import 'package:majlis/admin/publish.dart';
import 'package:majlis/admin/workbench.dart';
import 'package:majlis/content/check/rules.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/release/content_control.dart';
import 'package:majlis/content/release/rehearse.dart';
import 'package:majlis/content/release/shelf.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/core/times.dart';
import 'package:majlis/features/host/salloum.dart';
import 'package:majlis/harbouq/games/mix.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/host/harbouq.dart';
import 'package:majlis/harbouq/road/road.dart';
import 'package:majlis/widgets/background_theme.dart';

import 'admin_helpers.dart';
import 'content_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a content file', () {
    final flat = <String, dynamic>{
      'pack': 'x',
      'items': <dynamic>[
        {'id': 'a1', 'text': 'واحد'},
        {'id': 'a2', 'text': 'اثنين'},
      ],
    };
    final game = <String, dynamic>{
      'game': 'liar',
      'levels': <dynamic>[
        {
          'id': 'lv1',
          'title': 'أول',
          'items': <dynamic>[
            {'id': 'q1'},
            {'id': 'q2'},
          ],
        },
        {
          'id': 'lv2',
          'title': 'ثاني',
          'items': <dynamic>[
            {'id': 'q3'},
          ],
        },
      ],
    };
    List<Object?> ids(Json file) => [for (final p in file.places) file.at(p)['id']];

    test('has a place for its top, its items and its levels', () {
      expect(ids(flat), [null, 'a1', 'a2']);
      expect(ids(game), [null, 'lv1', 'q1', 'q2', 'lv2', 'q3']);
      expect(game.at((level: 0, item: null)), {'id': 'lv1', 'title': 'أول'});
      expect(game.at(top), {'game': 'liar'});
    });

    test('is never changed: a change makes another one', () {
      final before = jsonEncode([flat, game]);
      expect(flat.put((level: null, item: 1), {'id': 'a2', 'text': 'غيره'}).at((level: null, item: 1))['text'], 'غيره');
      expect(ids(flat.insert((level: null, item: 2), {'id': 'a3'})), [null, 'a1', 'a2', 'a3']);
      expect(ids(flat.without((level: null, item: 0))), [null, 'a2']);
      expect(ids(flat.moved((level: null, item: 0), 1)), [null, 'a2', 'a1']);
      expect(flat.put(top, {'pack': 'y'}), {...flat, 'pack': 'y'});
      // A level keeps its items, whatever is written about it.
      expect(ids(game.put((level: 0, item: null), {'id': 'lvX', 'title': 'ث'})), [null, 'lvX', 'q1', 'q2', 'lv2', 'q3']);
      expect(ids(game.put((level: 1, item: 0), {'id': 'q9'})), [null, 'lv1', 'q1', 'q2', 'lv2', 'q9']);
      expect(ids(game.moved((level: 1, item: null), -1)), [null, 'lv2', 'q3', 'lv1', 'q1', 'q2']);
      expect(ids(game.without((level: 0, item: 1))), [null, 'lv1', 'q1', 'lv2', 'q3']);
      expect(game.among((level: 0, item: 1)), 2);
      expect(jsonEncode([flat, game]), before);
    });

    test('from outside is let in only when it can be shown', () {
      expect(openFile('{"items": [{"id": "x"}]}'), {
        'items': [
          {'id': 'x'},
        ],
      });
      for (final (text, why) in [
        ('{"items": [\n  {"id": "x",}\n]}', 'مكتوب غلط بالسطر 2'),
        ('[1, 2]', 'مش ملف محتوى'),
        ('{"items": "x"}', 'مش ملف محتوى'),
        ('{"items": ["x"]}', 'مش ملف محتوى'),
        ('{"levels": [{"id": "lv1"}]}', 'محطة ما فيها "items"'),
      ]) {
        expect(() => openFile(text), throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(why))), reason: text);
      }
    });
  });

  test('an item is known by what it says', () {
    expect(titleOf({'start': 'الجار قبل…', 'end': 'الدار'}), 'الجار قبل… الدار');
    final road = contentFile('harbouq/road.json').json;
    final titles = {
      for (final p in road.places)
        if (p.item != null) kindOf('harbouq/road.json', road.at(p)): titleOf(road.at(p)),
    };
    expect(titles.keys.toSet(), {for (final g in HarbouqGame.puzzles) g.id});
    for (final MapEntry(key: kind, value: title) in titles.entries) {
      expect(title.length, greaterThan(4), reason: '$kind: «$title»');
    }
    expect(
      titleOf({
        'code': '482',
        'tries': const ['123'],
      }),
      '🔐 482',
    );
    expect(titleOf({'id': 'x'}), '');
  });

  test('a number may be written in any digits', () {
    expect([numberIn('8'), numberIn(' ٦٠ '), numberIn('0.12'), numberIn('٠٫٥'), numberIn('ثمانية'), numberIn('')], [8, 60, .12, .5, null, null]);
  });

  test('a new item gets the next id that nobody has', () {
    expect(nextId('t099', {'t099'}), 't100');
    expect(nextId('d009', {'d010', 'd011'}), 'd012');
    expect(nextId('majlis_1_3', {}), 'majlis_1_4');
    expect(nextId('ramadan', {}), 'ramadan_2');
  });

  group('the form', () {
    test('knows all that the app’s own content says, and what goes in it', () {
      for (final MapEntry(key: name, value: file) in allContent().entries) {
        for (final place in file.places) {
          final item = file.at(place), fields = {for (final f in fieldsOf(kindOf(name, item), place: place)) f.name: f};
          for (final MapEntry(:key, :value) in item.entries) {
            if (place == top && const {'pack', 'type', 'version', 'game'}.contains(key) || key == 'type' && name == 'harbouq/road.json') continue;
            // Those nobody writes by hand have no box.
            if (place.item != null && (made[kindOf(name, item)]?.contains(key) ?? false)) {
              expect(fields, isNot(contains(key)), reason: '$name: $key');
              continue;
            }
            final f = fields[key];
            expect(f, isNotNull, reason: '$name: $key');
            expect(
              switch (f!.takes) {
                Takes.text || Takes.moment => value is String,
                Takes.number => value is num,
                Takes.yesNo => value is bool,
                Takes.texts => value is List && value.every((v) => v is String),
                Takes.parts => value is List && value.every((v) => v is Map && v.keys.every(f.parts.map((p) => p.name).contains)),
              },
              isTrue,
              reason: '$name: $key',
            );
            final choices = f.choicesIn?.call(item, file.at(top)) ?? f.choices;
            for (final v in f.takes == Takes.texts ? value as List : [value]) {
              if (choices != null) expect(choices.keys, contains(v), reason: '$name ${item['id']}: $key');
            }
          }
          for (final f in fields.values) {
            if (place != top && !f.optional) expect(item, contains(f.name), reason: '$name ${item['id']}');
          }
        }
      }
    });

    test('has a name for everything that can be picked in the story', () {
      Field of(String name) => fieldsOf('chapters', place: (level: null, item: 0)).firstWhere((f) => f.name == name);
      Field part(String name) => of('opening').parts.firstWhere((f) => f.name == name);
      expect(of('scene').choices!.keys, unorderedEquals([for (final s in GameScene.values) s.name]));
      expect(part('mood').choices!.keys.toSet(), {for (final m in HarbouqMood.values) m.name, for (final m in HostMood.values) m.name});
      expect(part('pose').choices!.keys, unorderedEquals([for (final p in ThiefPose.values) p.name]));
    });

    test('a puzzle that the app makes is a good one, of the game that was asked for', () {
      for (final kind in made.keys) {
        for (final grade in [1, 5, 10]) {
          final json = makeOne(kind, id: 'x_1', grade: grade), item = MixItem.fromJson(json);
          expect((item.game.id, item.id), (kind, 'x_1'));
          expect(mistakesIn(item, hasAsset: (_) => true), isEmpty);
          for (final (field, text) in textsIn(json)) {
            expect(text.length, lessThanOrEqualTo(textLimits['harbouq']![field] ?? 999), reason: '$kind $field');
          }
        }
      }
    });

    test('writes moments the way the game reads them', () {
      final at = DateTime(2027, 2, 8, 0, 5);
      expect(momentOf(momentText(at)).isAtSameMomentAs(at), isTrue);
    });
  });

  group('what changed', () {
    final live = Content.opened(files: allContent());
    Content after(String name, Json Function(Json file) change) => live.copyWith(files: {...live.files, name: change(live.files[name]!)});
    Place first(String name) => live.files[name]!.places.firstWhere((p) => p.item != null);

    test('is told item by item', () {
      expect(changesBetween(live, live), isEmpty);
      final draft = after('trivia_base.json', (f) {
        final one = f.at(first('trivia_base.json'));
        return f
            .put((level: null, item: 0), {...one, 'answer': 'غيره'})
            .without((level: null, item: 1))
            .insert((level: null, item: 1), {'id': 't999', 'text': 'جديد؟'});
      });
      final file = changesBetween(live, draft).single;
      expect((file.file, file.added, file.changed, file.removed, file.moved), ('trivia_base.json', 1, 1, 1, false));
      expect(file.changes.first.fields, [('answer', live.files['trivia_base.json']!.at((level: null, item: 0))['answer'], 'غيره')]);
      final moved = changesBetween(live, after('packs.json', (f) => f.moved((level: null, item: 1), 1))).single;
      expect(moved.changes, isEmpty);
      expect(moved.moved, isTrue);
    });

    List<String> said(Content draft, {DateTime? now}) => cautions(live, draft, now ?? DateTime(2027, 1, 10)).toList();

    test('nothing to say about the app’s own content, or a new question', () {
      expect(said(live), isEmpty);
      expect(said(after('who_base.json', (f) => f.insert((level: null, item: 0), {'id': 'w999', 'text': 'مين؟'}))), isEmpty);
      expect(said(after('daily_base.json', (f) => f.insert((level: null, item: f.places.length - 1), {'id': 'd999'}))), isEmpty);
    });

    test('a puzzle whose day has come has to stay where it is', () {
      expect(said(after('daily_base.json', (f) => f.moved((level: null, item: 20), 1))), [contains('لغز اليوم رقم 21')]);
      expect(said(after('daily_base.json', (f) => f.moved((level: null, item: 100), 1))), isEmpty);
      expect(said(live, now: DateTime(2027, 3, 25)), [contains('ألغاز اليوم بتخلص بعد')]);
    });

    test('and what goes away with the stars, and a pack that is too thin', () {
      expect(said(after('packs.json', (f) => f.without((level: null, item: 1)))), [contains('باقة «رمضان» انحذفت')]);
      expect(said(after('cases_base.json', (f) => f.without((level: null, item: 0)))), [contains('قضية «الدلّة الذهبية» انحذفت')]);
      expect(said(after('harbouq/road.json', (f) => f.without((level: 0, item: null)))), [contains('محطة «أول نظرة» انحذفت')]);
      expect(said(after('trivia_jordan.json', (f) => {...f, 'items': (f['items'] as List).take(10).toList()})), [contains('في 10 بس بـtrivia_jordan.json')]);
    });

    test('and a draft that was started from something else', () {
      final other = Content.opened(number: 7, files: {...live.files}..remove('who_jordan.json'));
      expect(cautions(live, other, DateTime(2027, 1, 10)), [contains('مبنية على الإصدار 7، والشغّال عند الناس المحتوى اللي جوّا التطبيق')]);
    });
  });

  group('the draft', () {
    late MemoryShelf shelf;
    ProviderContainer page(FakeDesk desk, {Map<String, String> remote = const {}}) {
      final box = ProviderContainer(
        overrides: [
          deskProvider.overrideWithValue(desk),
          pageShelfProvider.overrideWithValue(shelf),
          remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(remote)),
        ],
      );
      addTearDown(box.dispose);
      // The page keeps an eye on these.
      box
        ..listen(checkProvider, (_, _) {})
        ..listen(changesProvider, (_, _) {});
      return box;
    }

    Future<DraftController> open(ProviderContainer box) async {
      await box.read(ownPathsProvider.future);
      final draft = box.read(draftProvider.notifier);
      await draft.open(await box.read(liveProvider.future));
      return draft;
    }

    void answer(DraftController draft, ProviderContainer box, String text, {String? typing}) {
      final file = box.read(draftProvider)!.content.files['trivia_base.json']!;
      draft.setFile('trivia_base.json', file.put((level: null, item: 0), {...file.at((level: null, item: 0)), 'answer': text}), typing: typing);
    }

    String answerNow(ProviderContainer box) => box.read(draftProvider)!.content.files['trivia_base.json']!.at((level: null, item: 0))['answer'] as String;

    setUp(() => shelf = MemoryShelf());

    test('starts from what people have, and the app’s own content has no mistakes', () async {
      final box = page(FakeDesk());
      await open(box);
      expect(box.read(draftProvider)!.content.files.keys.toSet(), allContent().keys.toSet());
      final (mistakes, used) = box.read(checkProvider);
      expect(mistakes, isEmpty);
      expect(used.where((p) => p.endsWith('.mp3')).length, greaterThan(100));
      expect(box.read(changesProvider), isEmpty);
    });

    test('what is typed in one box in a row is one step back', () async {
      final box = page(FakeDesk()), draft = await open(box), was = answerNow(box);
      answer(draft, box, 'أ', typing: 'answer');
      answer(draft, box, 'أب', typing: 'answer');
      final turn = box.read(draftProvider)!.turn;
      answer(draft, box, 'أبج', typing: 'answer');
      expect(box.read(draftProvider)!.turn, turn, reason: 'the box is being typed in: nobody fills it again');
      answer(draft, box, 'غيره', typing: 'fact');
      draft.undo();
      expect(answerNow(box), 'أبج');
      draft.undo();
      expect(answerNow(box), was);
      draft.undo();
      expect(box.read(draftProvider)!.before, isEmpty);
    });

    test('is there again the next time, unless nothing was changed', () async {
      final box = page(FakeDesk()), draft = await open(box);
      answer(draft, box, 'غيره');
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final next = page(FakeDesk());
      await open(next);
      expect(answerNow(next), 'غيره');
      expect(next.read(changesProvider).single.changed, 1);

      next.read(draftProvider.notifier).start(await next.read(liveProvider.future));
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final desk = FakeDesk()..put(3, changed: {'packs.json': _withoutJordan});
      final later = page(desk, remote: {'content_release': '3'});
      await open(later);
      expect(later.read(draftProvider)!.content.number, 3);
    });

    test('and also when only a picture was changed, or it is out and not switched on yet', () async {
      final desk = FakeDesk(), box = page(desk), draft = await open(box);
      await draft.bring('assets/images/rounds/round_act_it.webp', Uint8List.fromList([1]));
      expect(box.read(untouchedProvider), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final next = page(desk);
      await open(next);
      expect(next.read(draftProvider)!.content.assets, contains('assets/images/rounds/round_act_it.webp'));

      answer(next.read(draftProvider.notifier), next, 'غيره');
      await next.read(publishProvider.notifier).publish('x');
      expect(next.read(untouchedProvider), isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      final later = page(desk);
      await open(later);
      expect(later.read(draftProvider)!.content.number, 1);
      expect(answerNow(later), 'غيره');

      // Once people have it, there is nothing between it and them.
      final live = page(desk, remote: {'content_release': '1'});
      await open(live);
      expect(live.read(changesProvider), isEmpty);
      expect(live.read(cautionsProvider), isEmpty);
    });

    test('says so when there is a newer release that it isn’t made of', () async {
      final desk = FakeDesk()..put(1), box = page(desk);
      await open(box);
      await box.read(publishedProvider.future);
      expect(box.read(cautionsProvider), [contains('الإصدار 1 نزل من قبل، ومسودتك مش مبنية عليه')]);
      box.read(draftProvider.notifier).start(await box.read(contentOfProvider(1).future));
      expect(box.read(cautionsProvider), [contains('مسودتك مبنية على الإصدار 1، والشغّال عند الناس المحتوى اللي جوّا التطبيق')]);
    });

    test('goes out as a release that phones play', () async {
      final desk = FakeDesk(), box = page(desk), draft = await open(box);
      answer(draft, box, 'غيره');
      await draft.bring('assets/images/rounds/eid.webp', Uint8List.fromList([1, 2, 3]));
      final cards = box.read(draftProvider)!.content.files['packs.json']!;
      draft.setFile('packs.json', cards.put((level: null, item: 1), {...cards.at((level: null, item: 1)), 'art': 'assets/images/rounds/eid.webp'}));
      await draft.bring('assets/images/rounds/unused.webp', Uint8List.fromList([4]));
      expect(box.read(newLooksProvider), ['assets/images/rounds/eid.webp', 'assets/images/rounds/unused.webp']);

      await box.read(publishProvider.notifier).publish('جواب جديد');
      expect(box.read(publishProvider).trouble, isNull);
      expect(box.read(publishProvider).number, 1);
      final out = desk.out.single;
      expect(out.note, 'جواب جديد');
      expect(out.release.files.keys.where((p) => p.endsWith('.json')).length, allContent().length);
      expect(out.release.files, contains('assets/images/rounds/eid.webp'));
      expect(out.release.files, isNot(contains('assets/images/rounds/unused.webp')));
      // Only what is new comes along, and everything is there to ask for.
      expect(desk.texts[1]!.keys, unorderedEquals([out.release.files['assets/content/trivia_base.json'], out.release.files['assets/content/packs.json']]));
      expect(desk.files.keys, containsAll(out.release.files.values));

      // A phone that hears of it.
      final phone = ProviderContainer(
        overrides: [
          remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep({'content_release': '1'})),
        ],
      );
      addTearDown(phone.dispose);
      await phone.read(contentProvider.notifier).follow(desk, rehearse: rehearse);
      expect(phone.read(contentProvider).number, 1);
      final bank = await phone.read(questionBankProvider.future);
      expect(bank.of(ContentKind.trivia).first.answer, 'غيره');
      expect((await phone.read(contentProvider).load('assets/images/rounds/eid.webp')).lengthInBytes, 3);

      // The draft goes on from there, and the next release brings only its news.
      final uploads = desk.uploads;
      expect(box.read(draftProvider)!.content.number, 1);
      answer(draft, box, 'وغيره');
      await box.read(publishProvider.notifier).publish('كمان');
      expect(box.read(publishProvider).number, 2);
      expect(desk.uploads - uploads, 1);
    });

    test('stays when it can’t go out, and nothing half is there', () async {
      final desk = FakeDesk()..trouble = const DeskTrouble('ما في نت');
      final box = page(desk), draft = await open(box);
      answer(draft, box, 'غيره');
      await box.read(publishProvider.notifier).publish('x');
      expect('${box.read(publishProvider).trouble}', 'ما في نت');
      expect(desk.out, isEmpty);
      expect(answerNow(box), 'غيره');
      desk.trouble = null;
      await box.read(publishProvider.notifier).publish('x');
      expect(desk.out.single.release.number, 1);
    });

    test('from an older release is that release again', () async {
      final desk = FakeDesk()
        ..put(1)
        ..put(2, changed: {'packs.json': _withoutJordan});
      final box = page(desk, remote: {'content_release': '2'}), draft = await open(box);
      expect(box.read(draftProvider)!.content.files['packs.json']!.places.length, allContent()['packs.json']!.places.length - 1);
      draft.start(await box.read(contentOfProvider(1).future));
      expect(box.read(changesProvider).single.added, 1);
      expect(box.read(cautionsProvider), [contains('مبنية على الإصدار 1، والشغّال عند الناس الإصدار 2')]);
      await box.read(publishProvider.notifier).publish('رجعة');
      expect(desk.out.last.release.number, 3);
      expect(desk.out.last.release.files['assets/content/packs.json'], desk.out.first.release.files['assets/content/packs.json']);
    });

    test('says which files GitHub doesn’t have', () async {
      final box = page(FakeDesk()), draft = await open(box);
      expect(await box.read(newForAppProvider.future), isEmpty);
      answer(draft, box, 'غيره');
      // The same picture again is nothing new, another one in its place is.
      await draft.bring('assets/images/rounds/round_trivia.webp', File('assets/images/rounds/round_trivia.webp').readAsBytesSync());
      await draft.bring('assets/images/rounds/round_act_it.webp', Uint8List.fromList([1]));
      expect(await box.read(newForAppProvider.future), ['assets/content/trivia_base.json', 'assets/images/rounds/round_act_it.webp']);
    });

    test('the days that passed are the days of the clock', () async {
      await withClock(Clock.fixed(DateTime(2026, 12, 20)), () async {
        final box = page(FakeDesk()), draft = await open(box);
        final days = box.read(draftProvider)!.content.files['daily_base.json']!;
        draft.setFile('daily_base.json', days.moved((level: null, item: 25), 1));
        expect(box.read(cautionsProvider), isEmpty);
        draft.setFile('daily_base.json', days.moved((level: null, item: 5), 1));
        expect(box.read(cautionsProvider), hasLength(1));
      });
    });
  });

  test('a release number that isn’t there is said', () async {
    final box = ProviderContainer(overrides: [deskProvider.overrideWithValue(FakeDesk())]);
    addTearDown(box.dispose);
    await expectLater(box.read(contentOfProvider(9).future), throwsA(isA<DeskTrouble>()));
  });
}

Json _withoutJordan(Json file) => file.without(file.places.firstWhere((p) => file.at(p)['id'] == 'jordan'));
