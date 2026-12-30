import '../../cases/case_file.dart';
import '../../daily/daily_puzzle.dart';
import '../../harbouq/engine/content.dart';
import '../../harbouq/games/cipher.dart';
import '../../harbouq/games/eagle_eye.dart';
import '../../harbouq/games/liar.dart';
import '../../harbouq/games/mix.dart';
import '../../harbouq/games/safe.dart';
import '../../harbouq/games/threads.dart';
import '../../harbouq/games/witness.dart';
import '../../harbouq/make/scene_maker.dart';
import '../../harbouq/road/road.dart';
import '../../harbouq/scene/scene.dart';
import '../content_file.dart';
import '../items.dart';
import '../packs.dart';

/// The most letters a text may have, by where it is written and its field
/// there. The tests play with texts this long on the smallest phones (see
/// test/long_texts.dart): a longer one could come out too small to read.
const textLimits = <String, Map<String, int>>{
  'packs': {'name': 12, 'line': 80, 'says.text': 80},
  'trivia': {'text': 90, 'answer': 30, 'wrong': 30, 'fact': 90},
  'who': {'text': 80},
  'act': {'text': 28},
  'proverbs': {'start': 32, 'end': 32, 'meaning': 50},
  'dares': {'text': 70},
  'dialects': {'text': 50, 'meaning': 55},
  'riddles': {'text': 15, 'others': 15, 'clues': 50},
  'pairs': {'ask': 45, 'sides.text': 26, 'sides.says': 45, 'why': 50},
  'cases': {'title': 20, 'intro': 140, 'evidence.text': 75, 'suspects.name': 14, 'suspects.role': 20, 'suspects.statement': 80, 'hint': 60, 'solution': 170},
  'daily': {'clues': 50, 'fact': 80},
  'chapters': {'title': 14, 'lost': 18, 'fact': 70, 'opening.text': 130, 'ending.text': 130, 'accuse.says': 90},
  'levels': {'title': 18, 'why': 110, 'found': 110},
  'harbouq': {'intro': 60, 'story': 140, 'suspects.says': 85, 'hints': 55, 'explanation': 190, 'text': 60, 'meaning': 120, 'outcome': 60},
};

/// How many items of its own a pack needs in a file to feel like that pack.
/// Three wheels of eight, in a long evening, turn 24 dares.
const enoughOf = {'trivia': 25, 'who': 30, 'act': 40, 'dares': 24, 'proverbs': 15, 'riddles': 12, 'pairs': 12};

/// Every text in [json] with the field it is in: `suspects.role` for a role
/// inside a list of suspects.
Iterable<(String field, String text)> textsIn(Object? json, [String field = '']) sync* {
  switch (json) {
    case final String text:
      yield (field, text);
    case final List<Object?> list:
      for (final j in list) {
        yield* textsIn(j, field);
      }
    case final Map<String, dynamic> map:
      for (final MapEntry(:key, :value) in map.entries) {
        yield* textsIn(value, field.isEmpty ? key : '$field.$key');
      }
  }
}

/// What players know an item by. The same twice is the same item twice.
String? sayingOf(Object item) => switch (item) {
  // One sentence may be said in two dialects.
  TriviaItem(:final text, :final answer, audio: _?) => '$text $answer',
  TriviaItem(:final text) || WhoItem(:final text) || ActWord(:final text) || DareItem(:final text) => text,
  ProverbItem(:final start) => start,
  RiddleItem(:final text) => text,
  PairItem(:final ask) => ask,
  CaseFile(:final title) => title,
  DailyPuzzle(:final answer) => answer,
  MixItem(:final inner) => sayingOf(inner),
  LiarPuzzle(:final story, :final statements) => '$story ${statements.map((s) => s.says).join(' ')}',
  CipherPuzzle(:final text) => text,
  _ => null,
};

/// Whether [text] asks, also with the words of someone else: «أكلتوا؟».
bool _asks(String text) => RegExp('؟»?\$').hasMatch(text);

/// The words of [text], plain and without «ال», «وال», «بال» and «لل».
Set<String> _words(String text) => {for (final w in plain(text).split(' ')) w.replaceFirst(RegExp('^(وال|بال|ال|لل)'), '')};

/// What is wrong with an item that the game can play all the same, or with a
/// level. [hasAsset] says whether the app has a picture or a sound.
Iterable<String> mistakesIn(Object item, {required bool Function(String path) hasAsset}) sync* {
  switch (item) {
    case ContentPack():
      if (item.needsUpdate) yield '"app" أحدث من هالنسخة، فما بقدر أفحص أسئلتها';
      if (item.art case final art? when !hasAsset(art)) yield 'الصورة مش موجودة: $art';
      for (final round in item.says.keys) {
        if (!item.has.contains(round)) yield 'سلّوم بيحكي عن "$round"، بس هالفقرة مش مكتوبة بـ"has"';
      }
    case TriviaItem(category: 'dialect'):
      if (item.audio == null || !hasAsset('assets/${item.audio}')) yield 'ملف الصوت مش موجود: ${item.audio}';
    case TriviaItem():
      if (!_asks(item.text)) yield 'السؤال ما بيخلص بـ«؟»';
      if (!TriviaItem.categories.containsKey(item.category)) yield 'ما في نوع أسئلة اسمه "${item.category}"';
      if (item.level < 1 || item.level > 3) yield 'المستوى ${item.level}، والمطلوب 1 أو 2 أو 3';
      if (!(item.source ?? '').startsWith('https://')) yield 'ما إله مصدر (رابط https)';
    case WhoItem():
      if (!_asks(item.text)) yield 'السؤال ما بيخلص بـ«؟»';
    case ActWord():
      if (!ActWord.categories.containsKey(item.category)) yield 'ما في نوع كلمات اسمه "${item.category}"';
    case DareItem():
      if (!DareItem.kinds.containsKey(item.kind)) yield (item.kind ?? '').isEmpty ? '"kind" ناقص أو فاضي' : 'ما في نوع أحكام اسمه "${item.kind}"';
    case ProverbItem():
      if (!ProverbItem.regions.containsKey(item.region)) yield 'ما في منطقة اسمها "${item.region}"';
    case RiddleItem():
      yield* _saidBy(item.clues, item.text);
    case PairItem():
      for (final s in item.sides) {
        if (s.traits.isEmpty) yield '«${s.text}» ما بيقول شي عن اللي بيختاره (traits)';
      }
      for (final t in item.sides[0].traits.where(item.sides[1].traits.contains)) {
        yield 'نفس الصفة عالخيارين: $t';
      }
    case CaseFile():
      yield* _caseMistakes(item);
    case DailyPuzzle():
      yield* _puzzleMistakes(item);
    case HarbouqLevel():
      if (item.lives < 0 || item.chest < 0) yield 'في رقم تحت الصفر';
      if (item.boss && item.lives == 0) yield 'محطة النهاية لازم يكون فيها قلوب (lives)';
    case Chapter():
      if (item.opening.isEmpty || item.ending.isEmpty) yield 'الفصل ما إله بداية أو ما إله نهاية';
      if (item.accused.isNotEmpty && item.accused.where((a) => a.isGuilty).length != 2) yield 'لازم اثنين من المتهمين يكونوا الملثّم، لا أكثر ولا أقل';
    case MixItem():
      if (item.seconds <= 0) yield 'ما إلها وقت (seconds)';
      yield* mistakesIn(item.inner, hasAsset: hasAsset);
    case LiarPuzzle():
      if (item.statements.length < 3 || item.statements.length > 4) yield '${item.statements.length} بيحكوا، والمطلوب 3 أو 4';
      if (item.hints.isEmpty) yield 'ما في تلميحات';
      if (item.scene case final scene?) yield* _sceneMistakes(scene);
    case EyePuzzle():
      yield* _eyeMistakes(item);
    case WitnessPuzzle():
      if (item.look < 4 || item.look > 15) yield 'بيتفرّجوا ${item.look} ثواني، والمطلوب من 4 لـ15';
      if (item.asks.length > 5) yield '${item.asks.length} أسئلة، والحد 5';
      if (item.mistakes >= item.asks.length) yield 'مسموح يغلط بكل الأسئلة';
      if (item.scene case final scene?) yield* _sceneMistakes(scene);
    case SafePuzzle():
      if (item.attempts < 1) yield 'ما في ولا محاولة';
    case CipherPuzzle():
      if (item.given.difference(item.letters) case final others when others.isNotEmpty) yield 'مكشوف حرف مش بالجملة: ${others.join(' ')}';
      if (item.letters.difference(item.given).length < 3) yield 'ضلّ أقل من 3 حروف ينفكّوا';
    case ThreadsPuzzle():
      if (item.clues.length > 9) yield '${item.clues.length} أدلة، والحد 9';
  }
}

Iterable<String> _caseMistakes(CaseFile c) sync* {
  if (c.evidence.length != 3) yield '${c.evidence.length} أدلة، والمطلوب 3';
  if (c.suspects.length != 4) yield '${c.suspects.length} مشتبه فيهم، والمطلوب 4';
  if ({for (final s in c.suspects) s.name}.length != c.suspects.length) yield 'في اثنين من المشتبه فيهم إلهم نفس الاسم';
  final culprit = c.culpritSuspect.name;
  if (c.hint.contains(culprit)) yield 'التلميح بيقول اسم المذنب «$culprit»';
  if (!c.solution.contains(culprit)) yield 'الحل ما بيقول اسم المذنب «$culprit»';
}

Iterable<String> _puzzleMistakes(DailyPuzzle p) sync* {
  if (!DailyPuzzle.categories.containsKey(p.category)) yield 'ما في نوع ألغاز اسمه "${p.category}"';
  if (p.letters.length < 3 || p.letters.length > 10) yield 'الجواب ${p.letters.length} حروف، والمطلوب من 3 لـ10';
  if (!RegExp('^[\u0621-\u063A\u0641-\u064A ]+\$').hasMatch(p.answer)) yield 'الجواب لازم يكون حروف عربية بس، بدون تشكيل ولا أرقام';
  if (p.fact.trim().isEmpty) yield 'ما في معلومة (fact)';
  yield* _saidBy(p.clues, p.answer);
}

/// The [clues] that say a word of the [answer].
Iterable<String> _saidBy(List<String> clues, String answer) sync* {
  final words = _words(answer);
  for (final clue in clues) {
    if (_words(clue).any(words.contains)) yield 'التلميح «$clue» بيقول الجواب';
  }
}

/// Everything has to be in the picture, and nothing behind anything else.
Iterable<String> _sceneMistakes(Scene s) sync* {
  for (final (i, t) in s.things.indexed) {
    if (!s.holds(t)) yield '${t.what.title} طالع عن الصورة';
    for (final other in s.things.skip(i + 1)) {
      if (s.overlap(t, other) > SceneMaker.hidden) yield '${t.what.title} و${other.what.title} فوق بعض';
    }
  }
}

Iterable<String> _eyeMistakes(EyePuzzle p) sync* {
  if (p.changes.length < 2 || p.changes.length > 6) yield '${p.changes.length} فروقات، والمطلوب من 2 لـ6';
  yield* {..._sceneMistakes(p.before), ..._sceneMistakes(p.after)};
  for (final (i, c) in p.changes.indexed) {
    final what = p.scene.things[c.thing].what;
    if (c.to == what) yield '${what.title} بيتبدّل بنفسه';
    // What looks the same after it is no difference.
    if (c.kind == ChangeKind.flip && !what.flips || c.kind == ChangeKind.tilt && !what.tilts || c.kind == ChangeKind.tint && !what.tints) {
      yield '${p.told(c)}، بس هاد ما بيبيّن عليه';
    }
    // A tap finds the difference it is on and no other.
    if (p.placesOf(c.thing).any((at) => p.changeAt(at.center.dx, at.center.dy) != i)) yield '${what.title} قريب كثير من شي ثاني';
  }
}
