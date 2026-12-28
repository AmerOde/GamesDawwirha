import 'package:flutter/foundation.dart';

import '../content/check/rules.dart';
import '../content/items.dart';
import '../daily/daily_puzzle.dart';
import '../harbouq/games/eagle_eye.dart';
import '../harbouq/harbouq_game.dart';
import '../harbouq/suspects.dart';
import 'content.dart';

/// What goes in a field.
enum Takes { text, number, yesNo, moment, texts, pairs, parts }

/// A picture or a sound that a field can name, and where it is then.
enum Shows {
  picture(''),
  sound('assets/'),
  eyeThing('assets/images/harbouq/eye/'),
  background('assets/images/backgrounds/');

  const Shows(this.folder);
  final String folder;

  /// The file that [value] stands for, or null when it isn't one (an emoji).
  String? pathOf(String value) => switch (this) {
    _ when value.isEmpty => null,
    background => '$folder$value.webp',
    eyeThing when !value.endsWith('.webp') => null,
    _ => '$folder$value',
  };
}

/// What the content page says about a field of an item, and lets in.
@immutable
class Field {
  const Field(
    this.name,
    this.label, {
    this.takes = Takes.text,
    this.optional = false,
    this.latin = false,
    this.hint,
    this.start,
    this.count = 1,
    this.choices,
    this.choicesIn,
    this.parts = const [],
    this.shows,
  });

  /// In the file.
  final String name;
  final String label;
  final Takes takes;

  /// An item may do without it. Emptied, it goes out of the file.
  final bool optional;

  /// English letters, a link or a number: written from the left.
  final bool latin;
  final String? hint;

  /// What a new item has here, when that isn't [blank].
  final Object? start;

  /// How many a list starts with.
  final int count;

  /// All that it can be, with how each is said.
  final Map<Object, String>? choices;

  /// The same, when that depends on the rest of the item or on the [top] of
  /// its file.
  final Map<Object, String> Function(Json item, Json top)? choicesIn;

  /// The fields of each object in a list of them.
  final List<Field> parts;

  final Shows? shows;

  Object get blank => switch (takes) {
    Takes.text || Takes.moment => '',
    Takes.number => 0,
    Takes.yesNo => false,
    Takes.texts => choices != null ? <Object?>[] : [for (var i = 0; i < count; i++) ''],
    Takes.pairs => [
      for (var i = 0; i < count; i++) ['', ''],
    ],
    Takes.parts => [for (var i = 0; i < count; i++) blankOf(parts)],
  };
}

/// Something new with these [fields].
Json blankOf(List<Field> fields) => {
  for (final f in fields)
    if (!f.optional) f.name: f.start ?? f.blank,
};

/// The fields of an item of the kind [kind] (see [kindOf]), in the order they
/// are written.
List<Field> fieldsOf(String kind, {required Place place}) => switch (place) {
  top => _top,
  (level: _?, item: null) => _level,
  _ => _fields[kind] ?? const [_id],
};

/// The most letters a field may have there.
int? limitOf(String kind, Place place, String field) {
  final where = place.level == null ? kind : (place.item == null ? 'levels' : 'harbouq');
  return textLimits[where]?[field];
}

/// What the checker says about [file], with every field called as its box is.
String inWords(String what, {required String file}) {
  final kinds = [
    ?_fields[kindOf(file)],
    if (file.startsWith('harbouq/'))
      for (final game in HarbouqGame.values) ?_fields[game.id],
    _level,
  ];
  Iterable<Field> named(String name, List<Field> fields) => fields.expand((f) => [if (f.name == name) f, ...named(name, f.parts)]);
  return what.replaceAllMapped(RegExp(r'"([\w.]+)"'), (m) {
    final name = m[1]!.split('.').last, field = kinds.expand((fields) => named(name, fields)).firstOrNull;
    return field == null ? m[0]! : '«${field.label}»';
  });
}

/// The kinds of items a pack can have, as the players know them.
const roundNames = {
  'trivia': '🧠 تحدي المعلومات',
  'who': '👀 مين فينا؟',
  'act': '🎭 مثّلها',
  'proverbs': '📜 كمّل المثل',
  'dares': '🎡 أحكام العجلة',
  'dialects': '🗣️ تحدي اللهجات',
};

/// What a file is called on the page.
String nameOf(String file) => switch (kindOf(file)) {
  'packs' => '🎁 كروت الباقات',
  'cases' => '🕵️ القضايا',
  'daily' => '🔍 لغز اليوم',
  final kind when file.startsWith('harbouq/') =>
    [
          for (final g in HarbouqGame.values)
            if (g.id == kind) '${g.emoji} ${g.title}',
        ].firstOrNull ??
        file,
  final kind => roundNames[kind] ?? file,
};

const _id = Field('id', 'الاسم الثابت (id)', latin: true, hint: 'الجوالات بتتذكّر العنصر من هالاسم، فلا تغيّره بعد ما ينزل');
const _family = Field('family', 'بيناسب العيلة كلها', takes: Takes.yesNo, start: true);
const _emoji = Field('emoji', 'الإيموجي');
const _explanation = Field('explanation', 'الشرح بعد الجواب');
const _hints = Field('hints', 'التلميحات', takes: Takes.texts);
const _hard = Field('hard', 'صعبة', takes: Takes.yesNo, optional: true);

const _top = [
  Field('about', 'ملاحظات للي بيكتب (ما بتبيّن باللعبة)', optional: true),
  Field('_note', 'ملاحظات للي بيكتب (ما بتبيّن باللعبة)', optional: true),
  Field('dialects', 'اللهجات', takes: Takes.parts, optional: true, parts: [Field('id', 'id', latin: true), Field('name', 'الاسم')]),
];

const _level = [
  _id,
  Field('title', 'اسم المرحلة'),
  Field('seconds', 'كم ثانية لكل تحدي', takes: Takes.number, start: 60),
  Field('lives', 'كم قلب', takes: Takes.number, optional: true),
  Field('hintBudget', 'كم تلميح بالمرحلة كلها', takes: Takes.number, optional: true),
];

const _countries = {
  'SA': 'السعودية',
  'AE': 'الإمارات',
  'KW': 'الكويت',
  'QA': 'قطر',
  'BH': 'البحرين',
  'OM': 'عُمان',
  'JO': 'الأردن',
  'IQ': 'العراق',
  'YE': 'اليمن',
  'SY': 'سوريا',
  'LB': 'لبنان',
  'PS': 'فلسطين',
  'EG': 'مصر',
  'SD': 'السودان',
  'LY': 'ليبيا',
  'TN': 'تونس',
  'DZ': 'الجزائر',
  'MA': 'المغرب',
};

final _fields = <String, List<Field>>{
  'packs': const [
    Field('id', 'الاسم الثابت (id)', latin: true, hint: 'بينكتب بأسماء ملفاتها، وما بيتغيّر أبداً'),
    Field('name', 'الاسم'),
    _emoji,
    Field('art', 'صورة بدل الإيموجي', optional: true, latin: true, shows: Shows.picture),
    Field('state', 'الحالة', choices: {'on': 'شغّالة', 'soon': 'قريباً (بتبيّن مقفولة)', 'hidden': 'مخفية'}, start: 'hidden'),
    Field('from', 'متى بتفتح', takes: Takes.moment, optional: true, hint: 'فاضي = من هلأ'),
    Field('to', 'متى بتسكّر', takes: Takes.moment, optional: true, hint: 'فاضي = دايماً'),
    Field('countries', 'بس لهالدول', takes: Takes.texts, optional: true, latin: true, choices: _countries, hint: 'ولا وحدة = لكل الدول'),
    Field('share', 'لكم جوال من كل 100', takes: Takes.number, optional: true, hint: 'فاضي = للكل'),
    Field('app', 'أقدم نسخة تطبيق بتقدر تلعبها', optional: true, latin: true, hint: 'مثل 1.2.0. فاضي = كل النسخ'),
    Field('access', 'مجانية أو مدفوعة', optional: true, choices: {'free': 'مجانية', 'paid': 'مدفوعة (بتبيّن مقفولة)'}),
    Field('has', 'الفقرات اللي إلها أسئلة خاصة فيها', takes: Takes.texts, optional: true, choices: roundNames),
    Field('line', 'شو بيقول سلّوم لما يختاروها', optional: true),
  ],
  'trivia': const [
    _id,
    Field('category', 'النوع', choices: TriviaItem.categories),
    Field('level', 'الصعوبة', takes: Takes.number, choices: {1: 'سهل', 2: 'وسط', 3: 'صعب'}, start: 2),
    Field('text', 'السؤال'),
    Field('answer', 'الجواب الصح'),
    Field('wrong', 'الأجوبة الغلط', takes: Takes.texts, count: 3),
    Field('fact', '«تعرف؟» (بتطلع بعد الجواب)', optional: true),
    _family,
    Field('source', 'المصدر', latin: true, hint: 'رابط الصفحة اللي تأكدت منها'),
  ],
  'who': const [_id, Field('text', 'السؤال'), _family],
  'act': const [_id, Field('category', 'النوع', choices: ActWord.categories), Field('text', 'الكلمة'), _family],
  'proverbs': const [
    _id,
    Field('region', 'من وين المثل', choices: ProverbItem.regions),
    Field('start', 'أول المثل'),
    Field('end', 'تكملته'),
    Field('meaning', 'معناه'),
    _family,
  ],
  'dares': const [_id, _emoji, Field('kind', 'النوع (صورته على العجلة)', choices: DareItem.kinds), Field('text', 'الحكم'), _family],
  'dialects': [
    _id,
    Field('dialect', 'اللهجة', choicesIn: (_, top) => _named(top['dialects'])),
    const Field('text', 'الجملة'),
    const Field('meaning', 'معناها'),
    const Field('audio', 'ملف الصوت', latin: true, shows: Shows.sound, hint: 'مثل audio/dialects/najdi_01.mp3'),
    const Field('female', 'صوت بنت', takes: Takes.yesNo),
  ],
  'cases': [
    _id,
    _emoji,
    const Field('title', 'اسم القضية'),
    const Field('intro', 'القصة'),
    const Field('evidence', 'الأدلة', takes: Takes.parts, count: 3, parts: [_emoji, Field('text', 'الدليل')]),
    const Field(
      'suspects',
      'المشتبه فيهم',
      takes: Takes.parts,
      count: 4,
      parts: [Field('id', 'id', latin: true), Field('name', 'الاسم'), _emoji, Field('role', 'مين هو'), Field('statement', 'شو قال')],
    ),
    Field('culprit', 'المذنب', choicesIn: (item, _) => _named(item['suspects'])),
    const Field('hint', 'التلميح', hint: 'بدون اسم المذنب'),
    const Field('solution', 'الحل', hint: 'لازم يكون فيه اسم المذنب'),
  ],
  'daily': const [
    _id,
    Field('category', 'النوع', choices: DailyPuzzle.categories),
    Field('answer', 'الجواب', hint: 'من 3 لـ10 حروف، بدون تشكيل'),
    Field('clues', 'التلميحات، من الصعب للسهل', takes: Takes.texts, count: 5),
    Field('fact', 'معلومة بعد الحل'),
  ],
  HarbouqGame.liar.id: [
    _id,
    const Field('story', 'القصة'),
    Field(
      'suspects',
      'مين بيحكي',
      takes: Takes.parts,
      count: 3,
      parts: [
        Field('who', 'مين', choicesIn: (_, _) => _regulars),
        const Field('says', 'شو قال'),
      ],
    ),
    Field('liar', 'الكذّاب', choicesIn: (_, _) => _regulars),
    _explanation,
    _hints,
    _hard,
  ],
  HarbouqGame.trick.id: [
    _id,
    _emoji,
    const Field('question', 'السؤال'),
    const Field('options', 'الخيارات', takes: Takes.texts, count: 4),
    Field('answer', 'الجواب الصح', choicesIn: (item, _) => _oneOf(item['options'])),
    _explanation,
    _hints,
    _hard,
  ],
  HarbouqGame.memory.id: const [
    _id,
    Field('pictures', 'الصور (إيموجي)', takes: Takes.texts, count: 6),
    Field('misses', 'كم غلطة مسموح', takes: Takes.number, start: 8),
    _explanation,
  ],
  HarbouqGame.missing.id: [
    _id,
    const Field('things', 'الأغراض (إيموجي)', takes: Takes.texts, count: 5),
    Field('missing', 'اللي بيختفي', choicesIn: (item, _) => _oneOf(item['things'])),
    const Field('decoys', 'خيارات غلط', takes: Takes.texts, count: 3),
    const Field('look', 'كم ثانية بيتفرّجوا', takes: Takes.number, start: 6),
    const Field('reshuffle', 'بيتغيّر ترتيبهم', takes: Takes.yesNo, optional: true),
    const Field('explanation', 'الشرح بعد الجواب', optional: true),
  ],
  HarbouqGame.connect.id: const [
    _id,
    Field('title', 'العنوان'),
    Field('pairs', 'الأزواج', takes: Takes.pairs, count: 4),
    Field('mistakes', 'كم غلطة مسموح', takes: Takes.number, optional: true),
    _explanation,
  ],
  HarbouqGame.eagleEye.id: [
    _id,
    const Field('scene', 'الخلفية', latin: true, shows: Shows.background),
    const Field(
      'things',
      'الأغراض',
      takes: Takes.parts,
      count: 5,
      parts: [
        Field('t', 'صورة أو إيموجي', latin: true, shows: Shows.eyeThing),
        Field('x', 'x (0 لـ1)', takes: Takes.number),
        Field('y', 'y (0 لـ1)', takes: Takes.number),
        Field('s', 'الحجم', takes: Takes.number, start: .12),
      ],
    ),
    Field(
      'diffs',
      'الفروقات',
      takes: Takes.parts,
      count: 3,
      parts: [
        Field('i', 'أي غرض', takes: Takes.number, choicesIn: (item, _) => _placesOf(item['things'])),
        Field('kind', 'شو بيصير فيه', choicesIn: (_, _) => {for (final k in DiffKind.values) k.name: k.word}),
        const Field('to', 'شو بيصير بداله', optional: true, latin: true, shows: Shows.eyeThing),
      ],
    ),
    const Field('mistakes', 'كم غلطة مسموح', takes: Takes.number, start: 3),
  ],
};

final Map<Object, String> _regulars = {for (final s in Suspect.values) s.id: s.name};

Map<Object, String> _named(Object? list) => {
  if (list is List)
    for (final j in list)
      if (j case {'id': final String id, 'name': final String name} when id.isNotEmpty) id: name,
};

Map<Object, String> _oneOf(Object? list) => {
  if (list is List)
    for (final text in list.whereType<String>())
      if (text.isNotEmpty) text: text,
};

Map<Object, String> _placesOf(Object? list) => {
  if (list is List)
    for (final (i, j) in list.indexed)
      if (j is Map) i: '${i + 1}. ${j['t']}',
};
