import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/harbouq/engine/achievements.dart';

/// Texts that say a number in words, where no code can write it for them:
/// the words, the number they stand for, and what it is now.
const _spelled = <(String, int, int)>[
  ('ستين ثانية من الجنون', 60, PartyNumbers.actSeconds),
  ('يلفّ كل جولتين', 2, PartyNumbers.wheelEvery),
  ('الجولة الأخيرة: كل النقاط دبل', 2, PartyNumbers.lastRoundTimes),
  ('الجولة الأخيرة: النقاط دبل', 2, PartyNumbers.lastRoundTimes),
  ('الجولة الأخيرة دبل', 2, PartyNumbers.lastRoundTimes),
  ('السؤال الذهبي • النقاط دبل', 2, PartyNumbers.goldenTimes),
  ('سؤال ذهبي: دبل', 2, PartyNumbers.goldenTimes),
  ('السؤال الذهبي! النقاط دبل', 2, PartyNumbers.goldenTimes),
  ('والأحلى ثلاثة وفوق', 3, PartyNumbers.groupMinPlayers),
  ('بقت لك محاولة وحدة', 1, CaseNumbers.maxWrong - 1),
  ('5 أسئلة من ألعاب مختلفة', 5, HarbouqNumbers.dailyQuestions),
];

void main() {
  test('a text that says a number in words still says the right one', () {
    final code = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart')) (path: f.path, text: f.readAsStringSync()),
    ];
    for (final (words, said, now) in _spelled) {
      final where = [
        for (final f in code)
          if (f.text.contains(words)) f.path,
      ];
      expect(where, isNotEmpty, reason: '«$words» is on no screen any more: take it off this list');
      expect(now, said, reason: '«$words» in ${where.join(' and ')} still says $said');
    }
  });

  test('تحدي الداهية gives the three hearts its rules promise', () {
    final j = jsonDecode(File('assets/content/harbouq/genius.json').readAsStringSync()) as Map<String, dynamic>;
    expect({for (final l in j['levels'] as List) (l as Map)['lives']}, {3}, reason: '«عندك 3 قلوب» in harbouq_game.dart');
  });

  test('an achievement that counts asks for the number it names', () {
    var counted = 0;
    // «3 نجوم في مرحلة»: the number there is the stars, not how many times.
    for (final a in achievements.where((a) => a.id != 'perfect_1')) {
      final n = RegExp(r'\d+(?!.*\d)').firstMatch(a.goalText)?.group(0);
      if (n == null) continue;
      expect(int.parse(n), a.goal, reason: '«${a.goalText}»');
      counted++;
    }
    expect(counted, greaterThan(9), reason: 'the numbers are not written with these digits any more');
  });

  test('the room rules let in as many players as the game does', () {
    final most = RegExp(r'players\.size\(\) <= (\d+)').firstMatch(File('firestore.rules').readAsStringSync())!.group(1)!;
    expect(int.parse(most), OnlineNumbers.maxPlayers);
  });
}
