import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/check/content_check.dart';
import 'package:majlis/content/check/laid_out.dart';
import 'package:majlis/content/check/rules.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/release/release.dart';

import 'content_helpers.dart';
import 'party_helpers.dart';

typedef Json = Map<String, dynamic>;

void main() {
  /// What the checker says after [spoil] is done to a copy of all the content.
  List<String> after(void Function(Map<String, Json> files) spoil) {
    final files = allContent();
    spoil(files);
    return [for (final m in checkContent(files, hasAsset: (path) => File(path).existsSync())) '$m'];
  }

  test('the app’s own content has no mistakes', () => expect(after((_) {}), isEmpty));

  test('and there is enough of it for a long night', () {
    for (final (kind, least) in [
      (ContentKind.trivia, 200),
      (ContentKind.who, 150),
      (ContentKind.act, 200),
      (ContentKind.proverbs, 100),
      (ContentKind.dares, 40),
      (ContentKind.dialects, 100),
    ]) {
      expect(wholeBank.of(kind).length, greaterThanOrEqualTo(least), reason: kind.file);
    }
    expect(wholeBank.of(ContentKind.trivia).where((q) => q.religious).length, greaterThanOrEqualTo(40));
    // What a pack has of its own is enough to feel like that pack.
    for (final MapEntry(key: name, value: least) in enoughOf.entries) {
      final kind = ContentKind.values.firstWhere((k) => k.file == name);
      for (final pack in packCards.where((p) => p.has.contains(name))) {
        expect(wholeBank.of(kind).where((i) => i.pack == pack.id).length, greaterThanOrEqualTo(least), reason: '${name}_${pack.id}.json');
      }
    }
    expect(contentFile('cases_base.json').json['items'], hasLength(greaterThanOrEqualTo(10)));
    expect(contentFile('daily_base.json').json['items'], hasLength(greaterThanOrEqualTo(121)));
  });

  test('laying a file out changes nothing it says', () {
    for (final name in allContent().keys) {
      final text = File('$contentDir/$name').readAsStringSync();
      expect(minified(laidOut(jsonDecode(text) as Json)), minified(text), reason: name);
    }
  });

  test('what fits on a line is on one line', () {
    final long = 'ا' * 150;
    expect(
      laidOut({
        'about': long,
        'items': [
          {'id': 'x1', 'text': 'كلمة «واحدة»', 'level': 1, 'at': 0.25, 'family': true, 'none': <Object>[]},
          {
            'id': 'x2',
            'text': long,
            'wrong': ['أ', 'ب'],
          },
        ],
      }),
      '''
{
  "about": "$long",
  "items": [
    {"id": "x1", "text": "كلمة «واحدة»", "level": 1, "at": 0.25, "family": true, "none": []},
    {
      "id": "x2",
      "text": "$long",
      "wrong": ["أ", "ب"]
    }
  ]
}
''',
    );
  });

  group('says what is wrong with', () {
    // One slip of the pen each, done to the fourth item of a file.
    final slips = <String, List<(String what, void Function(Json) slip)>>{
      'trivia_base.json': [
        ('"text" ناقص أو فاضي', (j) => j.remove('text')),
        ('"answer" ناقص أو فاضي', (j) => j['answer'] = ''),
        ('السؤال ما بيخلص بـ«؟»', (j) => j['text'] = 'وش لون الجمل'),
        ('في مسافة زيادة بـ"text"', (j) => j['text'] = 'وش لون  الجمل؟'),
        ('في مسافة زيادة بـ"answer"', (j) => j['answer'] = '${j['answer']} '),
        ('"text" طويل: 91 حرف، والحد 90', (j) => j['text'] = '${'ا' * 90}؟'),
        ('"wrong" طويل: 31 حرف، والحد 30', (j) => (j['wrong'] as List)[2] = 'ا' * 31),
        ('2 أجوبة غلط، والمطلوب 3', (j) => (j['wrong'] as List).removeLast()),
        ('الجواب الصح مكتوب كمان مع الأجوبة الغلط', (j) => (j['wrong'] as List)[1] = j['answer']),
        ('نفس النص مكتوب مرتين بـ"wrong"', (j) => (j['wrong'] as List)[1] = (j['wrong'] as List)[0]),
        ('ما في نوع أسئلة اسمه "history"', (j) => j['category'] = 'history'),
        ('المستوى 4، والمطلوب 1 أو 2 أو 3', (j) => j['level'] = 4),
        ('ما إله مصدر (رابط https)', (j) => j.remove('source')),
        ('ما إله مصدر (رابط https)', (j) => j['source'] = 'جوجل'),
        ('مش مكتوب إنه بيناسب العيلة ("family": true)', (j) => j.remove('family')),
        ('الـid مستخدم كمان بـtrivia_base.json (t001)', (j) => j['id'] = 't001'),
        ('نفس النص مكتوب كمان بـtrivia_base.json (t003)', (j) => j['text'] = 'أطْوَل مبنى بالعالَم: برج خليفة… في أي مدينه؟'),
      ],
      'who_youth.json': [('السؤال ما بيخلص بـ«؟»', (j) => j['text'] = 'أكثر واحد ينام')],
      'act_base.json': [('ما في نوع كلمات اسمه "x"', (j) => j['category'] = 'x')],
      'proverbs_family.json': [('ما في منطقة اسمها "x"', (j) => j['region'] = 'x'), ('"end" ناقص أو فاضي', (j) => j.remove('end'))],
      'dares_jordan.json': [
        ('"emoji" ناقص أو فاضي', (j) => j.remove('emoji')),
        ('"kind" ناقص أو فاضي', (j) => j.remove('kind')),
        ('ما في نوع أحكام اسمه "juggle"', (j) => j['kind'] = 'juggle'),
      ],
      'dialects_base.json': [
        ('ما في لهجة اسمها "martian"', (j) => j['dialect'] = 'martian'),
        ('ملف الصوت مش موجود: audio/x.mp3', (j) => j['audio'] = 'audio/x.mp3'),
        ('ملف الصوت مش موجود: null', (j) => j.remove('audio')),
      ],
      'cases_base.json': [
        ('2 أدلة، والمطلوب 3', (j) => (j['evidence'] as List).removeLast()),
        ('3 مشتبه فيهم، والمطلوب 4', (j) => (j['suspects'] as List).removeLast()),
        ('في اثنين من المشتبه فيهم إلهم نفس الاسم', (j) => ((j['suspects'] as List)[2] as Json)['name'] = 'لولوة'),
        ('المذنب مش واحد من المشتبه فيهم', (j) => j['culprit'] = 'x'),
        ('التلميح بيقول اسم المذنب «تركي»', (j) => j['hint'] = 'شوفوا تركي'),
        ('الحل ما بيقول اسم المذنب «تركي»', (j) => j['solution'] = 'أخو العريس كذب'),
        ('"suspects.role" طويل: 21 حرف، والحد 20', (j) => ((j['suspects'] as List)[2] as Json)['role'] = 'ا' * 21),
      ],
      'daily_base.json': [
        ('4 تلميحات، والمطلوب 5', (j) => (j['clues'] as List).removeLast()),
        ('الجواب 2 حروف، والمطلوب من 3 لـ10', (j) => j['answer'] = 'قز'),
        ('الجواب لازم يكون حروف عربية بس، بدون تشكيل ولا أرقام', (j) => j['answer'] = 'نِفط'),
        ('ما في معلومة (fact)', (j) => j.remove('fact')),
        ('التلميح «سوق النَّفط كبير» بيقول الجواب', (j) => (j['clues'] as List)[2] = 'سوق النَّفط كبير'),
        ('ما في نوع ألغاز اسمه "x"', (j) => j['category'] = 'x'),
        ('نفس النص مكتوب كمان بـdaily_base.json (${_first['id']})', (j) => j['answer'] = _first['answer']),
      ],
    };
    for (final MapEntry(key: file, value: list) in slips.entries) {
      for (final (what, slip) in list) {
        test('$file: $what', () {
          late final String id;
          final said = after((files) {
            final item = files[file]!.objects('items')[3];
            id = item['id'] as String;
            slip(item);
          });
          // An id taken from another item is said at the one that took it.
          expect(said, ['$file (${what.startsWith('الـid') ? 't001' : id}): $what']);
        });
      }
    }

    // The same for the second challenge of a game's first level.
    for (final (game, what, slip) in <(String, String, void Function(Json))>[
      ('liar', '2 بيحكوا، والمطلوب 3 أو 4', (j) => j['liar'] = (j['suspects'] = j.objects('suspects').take(2).toList()).first['who']),
      ('liar', 'ما في تلميحات', (j) => j.remove('hints')),
      ('liar', 'ما في واحد اسمه "abu_x"', (j) => j['liar'] = 'abu_x'),
      ('trick', 'الجواب مش من الخيارات', (j) => j['answer'] = 'x'),
      ('trick', '5 خيارات، والمطلوب من 2 لـ4', (j) => j['options'] = ['1', '2', '3', '4', '5']),
      ('trick', '"explanation" ناقص أو فاضي', (j) => j.remove('explanation')),
      ('memory', '3 صور، والمطلوب من 4 لـ8', (j) => j['pictures'] = ['🍉', '🍇', '🍊']),
      ('memory', 'المحاولات قليلة: 1', (j) => j['misses'] = 1),
      ('missing', '2 خيارات غلط، والمطلوب 3', (j) => (j['decoys'] as List).removeLast()),
      ('missing', 'واحد من الخيارات الغلط كان معروض، أو ما في خيارات', (j) => (j['decoys'] as List)[0] = '🍎'),
      ('connect', '2 أزواج، والمطلوب من 3 لـ6', (j) => j['pairs'] = (j['pairs'] as List).take(2).toList()),
      ('connect', 'في شي إله صاحبين', (j) => (j['pairs'] as List)[1] = (j['pairs'] as List)[0]),
      ('eagle_eye', 'الصورة مش موجودة: assets/images/backgrounds/bg_moon.webp', (j) => j['scene'] = 'bg_moon'),
      ('eagle_eye', '2 فروقات، والمطلوب من 3 لـ6', (j) => (j['diffs'] as List).removeLast()),
      ('eagle_eye', '🌙 طالع عن الصورة', (j) => _thing(j, 3)['y'] = .02),
      ('eagle_eye', '🥁 بيتبدّل بنفسه', (j) => ((j['diffs'] as List)[2] as Json)['to'] = '🥁'),
      (
        'eagle_eye',
        '🏺 قريب كثير من الفرق 🌙',
        (j) => _thing(j, 2)
          ..['x'] = .85
          ..['y'] = .3,
      ),
      ('genius', 'ما في لعبة اسمها "x"', (j) => j['type'] = 'x'),
    ]) {
      test('harbouq/$game.json: $what', () {
        final said = after((files) => slip(files['harbouq/$game.json']!.objects('levels').first.objects('items')[1]));
        final id = contentFile('harbouq/$game.json').json.objects('levels').first.objects('items')[1]['id'];
        expect(said, ['harbouq/$game.json ($id): $what']);
      });
    }

    // And for whole levels, cards and files.
    for (final (where, what, slip) in <(String, String, void Function(Map<String, Json>))>[
      ('harbouq/liar.json (lv1)', 'في مرحلتين بهالاسم', (f) => f['harbouq/liar.json']!.objects('levels')[1]['id'] = 'lv1'),
      ('harbouq/liar.json (lv2)', 'ما إلها وقت (seconds)', (f) => f['harbouq/liar.json']!.objects('levels')[1].remove('seconds')),
      ('harbouq/liar.json (lv2)', '"title" ناقص أو فاضي', (f) => f['harbouq/liar.json']!.objects('levels')[1].remove('title')),
      ('harbouq/liar.json', 'مكتوب جوّاته "game": "trick"، وهذا مش اسمه', (f) => f['harbouq/liar.json']!['game'] = 'trick'),
      ('harbouq/genius.json (lv1)', 'القلوب (lives) 6، ولازم تكون أقل من التحديات', (f) => f['harbouq/genius.json']!.objects('levels')[0]['lives'] = 6),
      ('harbouq/genius.json (lv1)', 'مش مكتوب كم تلميح فيها (hintBudget)', (f) => f['harbouq/genius.json']!.objects('levels')[0].remove('hintBudget')),
      ('packs.json (ramadan)', '"line" ناقص أو فاضي', (f) => _card(f, 'ramadan').remove('line')),
      ('packs.json (youth)', 'ما في فقرة اسمها "songs"', (f) => _card(f, 'youth')['has'] = [..._card(f, 'youth')['has'] as List, 'songs']),
      ('packs.json (youth)', 'ما في شي بكرت الباقة اسمه "form"', (f) => _card(f, 'youth')['form'] = '2027-02-08T00:00:00+03:00'),
      ('packs.json (youth)', '"from": الوقت لازم يكون هيك: 2027-02-08T00:00:00+03:00', (f) => _card(f, 'youth')['from'] = '2027-02-08'),
      ('packs.json (youth)', '"to": الوقت لازم يكون هيك: 2027-02-08T00:00:00+03:00', (f) => _card(f, 'youth')['to'] = '2027-02-30T00:00:00+03:00'),
      (
        'packs.json (youth)',
        '"to" لازم يكون بعد "from"',
        (f) => _card(f, 'youth').addAll({'from': '2027-03-01T00:00:00+03:00', 'to': '2027-02-01T00:00:00+03:00'}),
      ),
      ('packs.json (youth)', 'الدولة بتنكتب بحرفين إنجليزي كبار، مثل "SA"', (f) => _card(f, 'youth')['countries'] = ['SA', 'ksa']),
      ('packs.json (youth)', 'النسبة (share) رقم من 0 لـ100', (f) => _card(f, 'youth')['share'] = 101),
      ('packs.json (youth)', 'مش رقم إصدار: "v2"', (f) => _card(f, 'youth')['app'] = 'v2'),
      ('packs.json (youth)', '"app" أحدث من هالنسخة، فما بقدر أفحص أسئلتها', (f) => _card(f, 'youth')['app'] = '99'),
      ('packs.json (youth)', '"access" لازم يكون free أو paid، مش "gold"', (f) => _card(f, 'youth')['access'] = 'gold'),
      ('packs.json (youth)', 'باقة مدفوعة: لا تكتب "has" ولا تحطّ أسئلتها هون، لأن أي حدا بيقدر يقرا هالملفات', (f) => _card(f, 'youth')['access'] = 'paid'),
      ('packs.json (youth)', 'الصورة مش موجودة: assets/images/x.webp', (f) => _card(f, 'youth')['art'] = 'assets/images/x.webp'),
      ('packs.json (base)', 'الباقة الأساسية لازم تكون للكل ودايماً، فما بيزبط فيها "to"', (f) => _card(f, 'base')['to'] = '2027-02-08T00:00:00+03:00'),
      ('proverbs_youth.json', 'الملف مش موجود', (f) => _card(f, 'youth')['has'] = [..._card(f, 'youth')['has'] as List, 'proverbs']),
      ('trivia_youth.json', 'مكتوب جوّاته "pack": "jordan"، وهذا مش اسمه', (f) => f['trivia_youth.json']!['pack'] = 'jordan'),
      ('trivia_eid.json', 'ما في شي باللعبة بيقرا هالملف. إذا كان لباقة، اكتبه بكرتها بـpacks.json', (f) => f['trivia_eid.json'] = {}),
      ('cases_base.json', 'الملف مش موجود', (f) => f.remove('cases_base.json')),
    ]) {
      test('$where: $what', () => expect(after(slip).where((m) => m.startsWith('$where: ')), ['$where: $what']));
    }

    test('nothing about a pack that opens later, for some, with a picture', () {
      expect(
        after(
          (f) => _card(f, 'youth').addAll({
            'state': 'soon',
            'from': '2027-02-08T00:00:00+03:00',
            'to': '2027-03-10T00:00:00+03:00',
            'countries': ['SA', 'KW'],
            'share': 25,
            'app': '1.0',
            'access': 'free',
            'art': 'assets/images/rounds/round_trivia.webp',
          }),
        ),
        isEmpty,
      );
    });

    test('a list that is missing, said in words', () {
      expect(after((f) => _card(f, 'ramadan').remove('has')), contains('packs.json (ramadan): "has" ناقص أو مش مكتوب صح'));
    });

    test('a base pack that is gone', () {
      expect(after((f) => f['packs.json']!['items'] = <Object>[]), contains('packs.json: ما في باقة أساسية (base)'));
    });

    test('a file that is not a list of items', () {
      expect(after((f) => f['daily_base.json'] = {'items': 'x'}), [startsWith('daily_base.json: في خانة نوعها غلط')]);
    });
  });
}

final _first = contentFile('daily_base.json').json.objects('items').first;
Json _thing(Json scene, int i) => (scene['things'] as List)[i] as Json;
Json _card(Map<String, Json> files, String id) => files['packs.json']!.objects('items').firstWhere((j) => j['id'] == id);
