import 'dart:math';

import '../../cases/case_file.dart';
import '../../daily/daily_puzzle.dart';
import '../../harbouq/engine/content.dart';
import '../../harbouq/games/connect.dart';
import '../../harbouq/games/eagle_eye.dart';
import '../../harbouq/games/genius.dart';
import '../../harbouq/games/liar.dart';
import '../../harbouq/games/memory.dart';
import '../../harbouq/games/missing.dart';
import '../../harbouq/games/trick.dart';
import '../content_file.dart';
import '../items.dart';
import '../packs.dart';

/// The most letters a text may have, by where it is written and its field
/// there. The tests play with texts this long on the smallest phones (see
/// test/long_texts.dart): a longer one could come out too small to read.
const textLimits = <String, Map<String, int>>{
  'packs': {'name': 12, 'line': 80},
  'trivia': {'text': 90, 'answer': 30, 'wrong': 30, 'fact': 90},
  'who': {'text': 80},
  'act': {'text': 28},
  'proverbs': {'start': 32, 'end': 32, 'meaning': 50},
  'dares': {'text': 70},
  'dialects': {'text': 50, 'meaning': 55},
  'cases': {'title': 20, 'intro': 140, 'evidence.text': 75, 'suspects.name': 14, 'suspects.role': 20, 'suspects.statement': 80, 'hint': 60, 'solution': 170},
  'daily': {'clues': 50, 'fact': 80},
  'levels': {'title': 16},
  'harbouq': {'title': 24, 'story': 140, 'suspects.says': 85, 'question': 90, 'options': 20, 'answer': 20, 'pairs': 16, 'hints': 55, 'explanation': 190},
};

/// How many items of its own a pack needs in a file to feel like that pack.
const enoughOf = {'trivia': 25, 'who': 30, 'act': 40, 'dares': 12};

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
  CaseFile(:final title) => title,
  DailyPuzzle(:final answer) => answer,
  GeniusItem(:final inner) => sayingOf(inner),
  ChoiceQuestion(:final question) => question,
  LiarPuzzle(:final story) => story,
  _ => null,
};

/// The words of [text], plain and without «ال», «وال», «بال» and «لل».
Set<String> _words(String text) => {for (final w in plain(text).split(' ')) w.replaceFirst(RegExp('^(وال|بال|ال|لل)'), '')};

/// What is wrong with an item that the game can play all the same, or with a
/// level. [hasAsset] says whether the app has a picture or a sound.
Iterable<String> mistakesIn(Object item, {required bool Function(String path) hasAsset}) sync* {
  switch (item) {
    case ContentPack():
      if (item.needsUpdate) yield '"app" أحدث من هالنسخة، فما بقدر أفحص أسئلتها';
      if (item.art case final art? when !hasAsset(art)) yield 'الصورة مش موجودة: $art';
    case TriviaItem(category: 'dialect'):
      if (item.audio == null || !hasAsset('assets/${item.audio}')) yield 'ملف الصوت مش موجود: ${item.audio}';
    case TriviaItem():
      if (!item.text.endsWith('؟')) yield 'السؤال ما بيخلص بـ«؟»';
      if (!TriviaItem.categories.containsKey(item.category)) yield 'ما في نوع أسئلة اسمه "${item.category}"';
      if (item.level < 1 || item.level > 3) yield 'المستوى ${item.level}، والمطلوب 1 أو 2 أو 3';
      if (!(item.source ?? '').startsWith('https://')) yield 'ما إله مصدر (رابط https)';
    case WhoItem():
      if (!item.text.endsWith('؟')) yield 'السؤال ما بيخلص بـ«؟»';
    case ActWord():
      if (!ActWord.categories.containsKey(item.category)) yield 'ما في نوع كلمات اسمه "${item.category}"';
    case DareItem():
      if (!DareItem.kinds.containsKey(item.kind)) yield (item.kind ?? '').isEmpty ? '"kind" ناقص أو فاضي' : 'ما في نوع أحكام اسمه "${item.kind}"';
    case ProverbItem():
      if (!ProverbItem.regions.containsKey(item.region)) yield 'ما في منطقة اسمها "${item.region}"';
    case CaseFile():
      yield* _caseMistakes(item);
    case DailyPuzzle():
      yield* _puzzleMistakes(item);
    case HarbouqLevel():
      if (item.seconds <= 0) yield 'ما إلها وقت (seconds)';
    case GeniusItem():
      yield* mistakesIn(item.inner, hasAsset: hasAsset);
    case LiarPuzzle():
      if (item.statements.length < 3 || item.statements.length > 4) yield '${item.statements.length} بيحكوا، والمطلوب 3 أو 4';
      if (item.hints.isEmpty) yield 'ما في تلميحات';
    case ChoiceQuestion():
      if (item.hints.isEmpty) yield 'ما في تلميحات';
    case MemoryBoard():
      if (item.pictures.length < 4 || item.pictures.length > 8) yield '${item.pictures.length} صور، والمطلوب من 4 لـ8';
      if (item.misses < item.pictures.length ~/ 2) yield 'المحاولات قليلة: ${item.misses}';
    case MissingRound():
      if (item.decoys.length != 3) yield '${item.decoys.length} خيارات غلط، والمطلوب 3';
    case ConnectBoard():
      if (item.pairs.length < 3 || item.pairs.length > 6) yield '${item.pairs.length} أزواج، والمطلوب من 3 لـ6';
    case EyeScene():
      yield* _sceneMistakes(item, hasAsset);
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
  final answer = _words(p.answer);
  for (final clue in p.clues) {
    if (_words(clue).any(answer.contains)) yield 'التلميح «$clue» بيقول الجواب';
  }
}

Iterable<String> _sceneMistakes(EyeScene s, bool Function(String path) hasAsset) sync* {
  final pictures = {
    'assets/images/backgrounds/${s.background}.webp',
    for (final look in [for (final t in s.things) t.look, for (final d in s.diffs) ?d.to])
      if (look.endsWith('.webp')) 'assets/images/harbouq/eye/$look',
  };
  for (final path in pictures) {
    if (!hasAsset(path)) yield 'الصورة مش موجودة: $path';
  }
  if (s.diffs.length < 3 || s.diffs.length > 6) yield '${s.diffs.length} فروقات، والمطلوب من 3 لـ6';
  for (final t in s.things) {
    if (t.x < .05 || t.x > .95 || t.y < .08 || t.y > .92) yield '${t.look} طالع عن الصورة';
  }
  for (final (i, d) in s.diffs.indexed) {
    final t = s.things[d.thing];
    if (d.to == t.look) yield '${t.look} بيتبدّل بنفسه';
    // A tap finds the difference it is on and no other, and what stays the
    // same is never close enough to be taken for it.
    if (s.diffAt(t.x, t.y) != i) yield '${t.look} قريب كثير من فرق ثاني';
    for (final (k, other) in s.things.indexed) {
      final dx = other.x - t.x, dy = (other.y - t.y) / EyeScene.aspect;
      if (k != d.thing && sqrt(dx * dx + dy * dy) <= s.reach(d)) yield '${other.look} قريب كثير من الفرق ${t.look}';
    }
  }
}
