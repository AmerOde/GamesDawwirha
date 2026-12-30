import 'dart:convert';

import 'package:majlis/content/check/rules.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/road/road.dart';

import 'content_helpers.dart';

/// Ten players whose names are as long as names can be, or close to it.
const longNames = [
  'أبو عبدالرحمن',
  'أم عبدالعزيزة',
  'عبدالمحسن خال',
  'الأستاذ مشعل',
  'نورة الصغيرة',
  'خالد العتيبي',
  'Mohammed Ali S',
  'سلطان الكبير',
  'جدّي أبو ناصر',
  'هيا بنت سعود',
];

/// [json], written in the content files as [kind], with every text as long as
/// the content check lets it be. Its own words are said again and again.
Map<String, dynamic> stretched(Map<String, dynamic> json, String kind) => _stretch(json, textLimits[kind]!, '') as Map<String, dynamic>;

Object? _stretch(Object? json, Map<String, int> limits, String field) => switch (json) {
  final String text => limits[field] == null || !_hasLetters.hasMatch(text) ? text : _fill(text, limits[field]!),
  final List<Object?> list => [for (final j in list) _stretch(j, limits, field)],
  final Map<String, dynamic> map => {for (final MapEntry(:key, :value) in map.entries) key: _stretch(value, limits, field.isEmpty ? key : '$field.$key')},
  _ => json,
};

final _hasLetters = RegExp(r'\p{L}', unicode: true);

String _fill(String text, int most) {
  final end = text.endsWith('؟') ? '؟' : '', words = text.replaceAll('؟', '').trim().split(' ');
  final out = [...words];
  for (var i = 0; out.join(' ').length < most; i++) {
    out.add(words[i % words.length]);
  }
  return '${out.join(' ').substring(0, most - end.length).trim()}$end';
}

/// The longest questions, answers, words, proverbs, dares and dialect lines
/// of all the packs, as if they were all in the base pack, and made as long as
/// they may be.
QuestionBank longestBank() => QuestionBank({
  ContentKind.trivia: _longest(ContentKind.trivia, {'text': 4, 'answer': 4, 'wrong': 4, 'fact': 4}),
  ContentKind.who: _longest(ContentKind.who, {'text': 6}),
  ContentKind.act: _longest(ContentKind.act, {'text': 12}),
  ContentKind.proverbs: _longest(ContentKind.proverbs, {'start': 4, 'end': 4, 'meaning': 4}),
  ContentKind.dares: _longest(ContentKind.dares, {'text': 10}),
  ContentKind.dialects: _longest(ContentKind.dialects, {'text': 5, 'meaning': 5}),
  ContentKind.riddles: _longest(ContentKind.riddles, {'text': 4, 'others': 4, 'clues': 4}),
  ContentKind.pairs: _longest(ContentKind.pairs, {'ask': 4, 'sides': 4, 'why': 4}),
});

/// The road after the masked one as it is, and one chapter more whose texts
/// are as long as they may be: its only stop has the biggest challenge of every
/// game.
Future<Road> longestRoad() {
  final chapters = contentFile('harbouq/chapters.json').json, road = contentFile('harbouq/road.json').json;
  final last = road.objects('levels').last;
  final all = [for (final stop in road.objects('levels')) ...stop.objects('items')]..sort((a, b) => jsonEncode(b).length.compareTo(jsonEncode(a).length));
  return Road.load(
    Files({
      '$contentDir/harbouq/chapters.json': jsonEncode({
        ...chapters,
        'items': [...chapters.objects('items'), stretched(chapters.objects('items').last, 'chapters')..['id'] = 'long'],
      }),
      '$contentDir/harbouq/road.json': jsonEncode({
        ...road,
        'levels': [
          ...road.objects('levels'),
          {
            ...stretched({...last}..remove('items'), 'levels'),
            'id': 'long_1',
            'chapter': 'long',
            'items': [
              for (final g in HarbouqGame.puzzles)
                if (all.firstWhere((j) => j['type'] == g.id) case final most)
                  // A sentence to decode has to fit the screen: as many lines as it has.
                  {...stretched(most, 'harbouq'), 'id': 'long_${g.id}', 'text': ?most['text']},
            ],
          },
        ],
      }),
    }),
  );
}

/// The longest items of [kind] by each of [fields], so many of each.
List<ContentItem> _longest(ContentKind kind, Map<String, int> fields) {
  final all = [
    for (final name in contentFiles())
      if (name.startsWith('${kind.file}_')) ...contentFile(name).json.objects('items'),
  ];
  int length(Object? v) => switch (v) {
    final String text => text.length,
    final List<Object?> texts => texts.fold(0, (n, t) => n > length(t) ? n : length(t)),
    final Map<String, dynamic> parts => length(parts.values.toList()),
    _ => 0,
  };
  final picked = {
    for (final MapEntry(key: field, value: n) in fields.entries) ...(all.toList()..sort((a, b) => length(b[field]).compareTo(length(a[field])))).take(n),
  };
  final file = {
    ...contentFile('${kind.file}_base.json').json,
    'items': [for (final j in picked) stretched(j, kind.file)],
  };
  return kind.read(ContentFile('the longest ${kind.file}', file), ContentPack.baseId);
}
