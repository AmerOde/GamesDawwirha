import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/game/models.dart';

/// Content made up for the recordings and never changed, so that new questions
/// in the game change no recording. Every text carries its id.

const packs = ['base', 'ramadan', 'family', 'jordan', 'youth', 'football'];

ContentPack packOf(String id) => ContentPack.values.byName(id);

const _topics = ['geo', 'deen', 'food', 'football', 'heritage', 'science', 'animals', 'general'];
const _things = ['food', 'places', 'activities', 'things', 'jobs', 'sports', 'animals', 'life'];
const _regions = ['gulf', 'levant', 'common'];

/// [base] items of a kind, and [own] more in every other pack.
List<T> _items<T>(String kind, int base, int own, T Function(String id, int i, ContentPack pack, bool safe) make) => [
  for (final p in packs)
    for (var i = 0; i < (p == 'base' ? base : own); i++) make('${kind}_${p}_$i', i, packOf(p), i % 4 != 3),
];

/// The usual bank, a [small] one that runs out in the middle of a party, or
/// one [without] some of the kinds.
QuestionBank frozenBank({bool small = false, Set<String> without = const {}}) {
  int n(String kind, int usual, int few) => without.contains(kind) ? 0 : (small ? few : usual);
  return QuestionBank(
    trivia: _items(
      't',
      n('trivia', 40, 5),
      n('trivia', 9, 2),
      (id, i, pack, safe) => TriviaItem(
        id: id,
        category: _topics[i % _topics.length],
        text: 'question $id',
        answer: 'right $id',
        wrong: ['wrong a $id', 'wrong b $id', 'wrong c $id'],
        familySafe: safe,
        pack: pack,
        level: 1 + i % 3,
      ),
    ),
    who: _items('w', n('who', 30, 4), n('who', 8, 2), (id, i, pack, safe) => WhoItem(id: id, text: 'who $id', familySafe: safe, pack: pack)),
    words: _items(
      'a',
      n('act', 80, 7),
      n('act', 10, 3),
      (id, i, pack, safe) => ActWord(id: id, category: _things[i % _things.length], text: 'word $id', familySafe: safe, pack: pack),
    ),
    proverbs: [
      for (final p in _items(
        'p',
        n('proverbs', 20, 6),
        n('proverbs', 5, 1),
        (id, i, pack, safe) =>
            ProverbItem(id: id, region: _regions[i % 3], start: 'start $id', end: 'end $id', meaning: 'meaning $id', familySafe: safe, pack: pack),
      ))
        // Only the family pack brings proverbs of its own.
        if (p.pack == packOf('base') || p.pack == packOf('family')) p,
    ],
    dares: _items(
      'd',
      n('dares', 14, 4),
      n('dares', 5, 1),
      (id, i, pack, safe) => DareItem(id: id, emoji: '🎲', text: 'dare $id', familySafe: safe, pack: pack),
    ),
    dialects: [
      for (var i = 0; i < n('dialects', 16, 4); i++)
        TriviaItem(
          id: 'l_$i',
          category: 'dialect',
          text: 'clip l_$i',
          answer: 'home l_$i',
          wrong: ['away a l_$i', 'away b l_$i', 'away c l_$i'],
          familySafe: true,
          pack: packOf('base'),
          audio: 'audio/l_$i.mp3',
        ),
    ],
  );
}

final frozenCases = [
  for (var i = 0; i < 5; i++)
    CaseFile(
      id: 'c_$i',
      emoji: '🕵️',
      title: 'case c_$i',
      intro: 'intro',
      evidence: const [Evidence('👣', 'a trace')],
      suspects: [for (var s = 0; s < 4; s++) Suspect(id: 's$s', name: 'suspect $s', emoji: '🙂', role: 'guest', statement: 'not me')],
      culprit: 's${i % 4}',
      hint: 'hint',
      solution: 'solution',
    ),
];
