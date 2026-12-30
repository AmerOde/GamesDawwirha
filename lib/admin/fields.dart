import 'package:flutter/foundation.dart';

import '../content/check/rules.dart';
import '../content/items.dart';
import '../daily/daily_puzzle.dart';
import '../harbouq/games/cipher.dart';
import '../harbouq/harbouq_game.dart';
import '../harbouq/scene/prop.dart';
import '../harbouq/suspects.dart';
import 'content.dart';

/// What goes in a field.
enum Takes { text, number, yesNo, moment, texts, parts }

/// A picture or a sound that a field can name, and where it is then.
enum Shows {
  picture(''),
  sound('assets/');

  const Shows(this.folder);
  final String folder;

  /// The file that [value] stands for, if there is one.
  String? pathOf(String value) => value.isEmpty ? null : '$folder$value';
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
    Takes.parts => [for (var i = 0; i < count; i++) blankOf(parts)],
  };
}

/// Whether the app can make up a puzzle of this kind by itself.
bool canMake(String kind) => made.containsKey(kind);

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
  // At a stop of the road, حربوق has something to say to each challenge.
  (level: _?, item: _) => [_id, _intro, ...?_fields[kind]?.skip(1)],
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
    const [_intro],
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
  'riddles': '💬 وش قصدي؟ (للي بيلعب لحاله)',
  'pairs': '🔮 أقرا أفكارك (للي بيلعب لحاله)',
};

/// What a file is called on the page.
String nameOf(String file) => switch (kindOf(file)) {
  'packs' => '🎁 كروت الباقات',
  'cases' => '🕵️ القضايا',
  'daily' => '🔍 لغز اليوم',
  'chapters' => '📖 فصول القصة',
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
  Field('title', 'اسم المحطة'),
  Field('why', 'شو علاقتها بالقضية (حربوق بيقولها قبل ما تبدأ)'),
  Field('found', 'شو لقينا فيها (حربوق بيقولها بعد ما تنحل)'),
  Field('chapter', 'بأي فصل (id الفصل)', latin: true),
  Field('boss', 'محطة النهاية', takes: Takes.yesNo, optional: true),
  Field('lives', 'كم قلب', takes: Takes.number, optional: true, hint: 'فاضي = بدون قلوب'),
  Field('chest', 'كم عدسة بالصندوق', takes: Takes.number, optional: true, hint: 'فاضي = ما في صندوق'),
];

/// What is made up by the app, and by nobody's hand: moving one thing there
/// would leave a puzzle with no answer, or with two. It can only be made anew
/// (see [makeOne]).
const made = <String, Set<String>>{
  'eagle_eye': {'place', 'things', 'diffs'},
  'witness': {'place', 'things', 'people', 'asks'},
  'safe': {'code', 'tries', 'signs', 'digits', 'lie'},
  'threads': {'people', 'spots', 'props', 'truth', 'clues', 'guilty'},
  'liar': {'place', 'things', 'taker'},
};

const _intro = Field('intro', 'شو بيقول حربوق بأول اللغز', optional: true, hint: 'فاضي = وحدة من جمله العادية');
const _seconds = Field('seconds', 'كم ثانية', takes: Takes.number, optional: true, hint: 'فاضي = المعتاد لهاللعبة');
const _mistakes = Field('mistakes', 'كم غلطة مسموح', takes: Takes.number, optional: true, hint: 'فاضي = المعتاد لهاللعبة');

final _beat = [
  Field(
    'who',
    'مين بيحكي',
    optional: true,
    choicesIn: (_, _) => {'thief': 'الملثّم', 'salloum': 'سلّوم', 'told': 'بدون اسم (سرد)', ..._regulars},
    hint: 'فاضي = حربوق',
  ),
  const Field('mood', 'وجه حربوق (أو سلّوم)', optional: true, choices: _moods),
  const Field('pose', 'وقفة الملثّم', optional: true, choices: _poses),
  const Field('text', 'شو بيقول'),
];

/// The faces of حربوق first, then those that only سلّوم has.
const _moods = {
  'normal': 'عادي',
  'thinking': 'بيفكّر',
  'win': 'واثق (غمزة)',
  'shocked': 'مصدوم',
  'investigate': 'بيحقّق',
  'laugh': 'بيضحك',
  'idea': 'لمعت معه',
  'point': 'بيأشّر',
  'lose': 'خيبة أمل',
  'cheer': 'بيشجّع',
  'announcing': 'سلّوم: بيعلن بالسمّاعة',
  'celebrating': 'سلّوم: بيحتفل',
  'happy': 'سلّوم: مبسوط',
  'laughing': 'سلّوم: ميّت ضحك',
  'cool': 'سلّوم: نظّارة شمس',
  'wink': 'سلّوم: بيغمز',
  'thumbsUp': 'سلّوم: برافو',
  'pointing': 'سلّوم: بيأشّر',
  'cheeky': 'سلّوم: مشاكس',
  'sarcastic': 'سلّوم: بيستهزئ',
  'puzzled': 'سلّوم: محتار',
  'sad': 'سلّوم: زعلان',
  'angry': 'سلّوم: معصّب',
  'facepalm': 'سلّوم: إيده على وجهه',
};
const _poses = {'idle': 'واقف', 'laugh': 'بيضحك', 'grab': 'بيسرق', 'run': 'بيركض', 'sneak': 'بيتسلّل', 'caught': 'انمسك'};
const _scenes = {
  'majlis': 'المجلس',
  'courtyard': 'حوش البيت',
  'camp': 'المخيّم بالبر',
  'city': 'المدينة',
  'harbouq': 'ساحة الحارة',
  'investigation': 'غرفة التحقيق',
  'stage': 'المسرح',
};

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
    Field(
      'says',
      'شو بيقول سلّوم أول كل فقرة',
      takes: Takes.parts,
      optional: true,
      hint: 'فاضي = كلامه المعتاد',
      parts: [
        Field('round', 'أي فقرة', choices: roundNames),
        Field('text', 'شو بيقول'),
      ],
    ),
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
  'riddles': const [
    _id,
    Field('text', 'الكلمة'),
    Field('others', 'كلمات ثانية على اللوح (بتزبط مع أول تلميح)', takes: Takes.texts, count: 5),
    Field('clues', 'شو بيقول سلّوم عنها، من الصعب للسهل', takes: Takes.texts, count: 4),
    _family,
  ],
  'pairs': const [
    _id,
    Field('ask', 'الموقف'),
    Field(
      'sides',
      'الخيارين',
      takes: Takes.parts,
      count: 2,
      parts: [
        _emoji,
        Field('text', 'الخيار'),
        Field('traits', 'شو بيقول عن اللي بيختاره', takes: Takes.texts, choices: PairItem.traits),
        Field('says', 'شو بيقوله سلّوم'),
      ],
    ),
    Field('his', 'شو بيختار سلّوم نفسه', takes: Takes.number, choices: {1: 'الأول', 2: 'الثاني'}, start: 1),
    Field('why', 'ليش (كلام سلّوم)'),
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
    Field(
      'alike',
      'لهجات بتقولها نفس الشي',
      takes: Takes.texts,
      optional: true,
      choicesIn: (_, top) => _named(top['dialects']),
      hint: 'ما بتطلع مع الأجوبة الغلط',
    ),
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
  'chapters': [
    _id,
    const Field('title', 'اسم الفصل'),
    const Field('scene', 'وين بيصير', choices: _scenes),
    Field('treasure', 'صورة الكنز', choicesIn: (_, _) => {for (final p in Prop.values) p.id: '${p.emoji} ${p.title}'}),
    const Field('lost', 'اسم الكنز'),
    const Field('fact', 'شو عرفنا عن الملثّم (بالدفتر)'),
    Field('opening', 'القصة قبل الفصل', takes: Takes.parts, parts: _beat),
    Field('ending', 'القصة بعد الفصل', takes: Takes.parts, parts: _beat),
    Field(
      'accuse',
      'المتهمين (بآخر فصل بس: اللاعب بيختار مين الملثّم)',
      takes: Takes.parts,
      optional: true,
      parts: [
        Field('who', 'مين', choicesIn: (_, _) => _regulars),
        const Field('guilty', 'هو الملثّم', takes: Takes.yesNo, optional: true),
        const Field('says', 'شو بيقول حربوق إذا اختاره وهو بريء', optional: true),
      ],
    ),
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
        const Field('claim', 'نفس الكلام للعبة، عشان تفحصه', optional: true, latin: true, hint: 'لا تغيّره بالإيد. فاضي بالقصص المكتوبة'),
      ],
    ),
    Field('liar', 'الكذّاب', choicesIn: (_, _) => _regulars),
    _explanation,
    _hints,
    _hard,
    _seconds,
  ],
  HarbouqGame.cipher.id: [
    _id,
    const Field('text', 'الجملة المشفّرة', hint: 'حروف عربية ومسافات بس'),
    const Field('given', 'الحروف المكشوفة من الأول', optional: true, hint: 'ورا بعض بدون مسافات، مثل: ابت'),
    const Field('meaning', 'شو بيقول حربوق بعد ما تنفك'),
    Field('from', 'من مين', optional: true, choices: {for (final f in CipherFrom.values) f.name: f.title}),
    _mistakes,
    _hard,
    _seconds,
  ],
  HarbouqGame.safe.id: [
    _id,
    Field('loot', 'شو جوّات الخزنة', choicesIn: (_, _) => {for (final p in Prop.values) p.id: '${p.emoji} ${p.title}'}),
    const Field('attempts', 'كم محاولة', takes: Takes.number, optional: true, hint: 'فاضي = 3'),
    _seconds,
  ],
  HarbouqGame.threads.id: [_id, const Field('outcome', 'شو طلع عن الشخص المطلوب', optional: true, hint: 'فاضي = «هو اللي ندوّر عليه!»'), _mistakes, _seconds],
  HarbouqGame.eagleEye.id: [_id, const Field('camera', 'صورة كاميرا وحدة بتنط بين قبل وبعد', takes: Takes.yesNo, optional: true), _mistakes, _seconds],
  HarbouqGame.witness.id: [_id, const Field('look', 'كم ثانية بيتفرّجوا', takes: Takes.number, start: 8), _mistakes, _seconds],
};

final Map<Object, String> _regulars = {for (final s in Suspect.values) s.id: s.name};

Map<Object, String> _named(Object? list) => {
  if (list is List)
    for (final j in list)
      if (j case {'id': final String id, 'name': final String name} when id.isNotEmpty) id: name,
};
