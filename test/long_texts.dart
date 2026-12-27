import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';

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

/// The longest questions, answers, words, proverbs, dares and dialect lines
/// of all the packs, as if they were all in the base pack.
QuestionBank longestBank() => QuestionBank({
  ContentKind.trivia: _longest(ContentKind.trivia, {'text': 4, 'answer': 4, 'wrong': 4, 'fact': 4}),
  ContentKind.who: _longest(ContentKind.who, {'text': 6}),
  ContentKind.act: _longest(ContentKind.act, {'text': 12}),
  ContentKind.proverbs: _longest(ContentKind.proverbs, {'start': 4, 'end': 4, 'meaning': 4}),
  ContentKind.dares: _longest(ContentKind.dares, {'text': 10}),
  ContentKind.dialects: _longest(ContentKind.dialects, {'text': 5, 'meaning': 5}),
});

/// The longest items of [kind] by each of [fields], so many of each.
List<ContentItem> _longest(ContentKind kind, Map<String, int> fields) {
  final all = [
    for (final name in contentFiles())
      if (name.startsWith('${kind.file}_')) ...contentFile(name).json.objects('items'),
  ];
  int length(Object? v) => switch (v) {
    final String text => text.length,
    final List<Object?> texts => texts.fold(0, (n, t) => n > length(t) ? n : length(t)),
    _ => 0,
  };
  final picked = {
    for (final MapEntry(key: field, value: n) in fields.entries) ...(all.toList()..sort((a, b) => length(b[field]).compareTo(length(a[field])))).take(n),
  };
  final file = {...contentFile('${kind.file}_base.json').json, 'items': picked.toList()};
  return kind.read(ContentFile('the longest ${kind.file}', file), ContentPack.baseId);
}
