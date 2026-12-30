import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/theme.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/solo/rival.dart';
import 'package:majlis/solo/solo_game.dart';
import 'package:majlis/solo/solo_record.dart';

const topics = ['deen', 'geo', 'food', 'football', 'heritage', 'science', 'animals', 'general'];
const me = Player(id: 1, name: 'نورة', emoji: '😎', color: AppColors.turquoise);

TriviaItem question(int i, {String pack = 'base', String? topic}) => TriviaItem(
  id: '$pack$i',
  category: topic ?? topics[i % topics.length],
  text: 'سؤال $i',
  answer: 'صح',
  wrong: const ['غلط أ', 'غلط ب', 'غلط ج'],
  level: i % 3 + 1,
  pack: pack,
);

ProverbItem proverb(int i) =>
    ProverbItem(id: 'p$i', region: 'gulf', start: 'اللي ما يعرف $i', end: i.isEven ? 'كلمة$i ثانية$i ثالثة$i' : 'وحيدة$i', meaning: 'معنى', pack: 'base');

RiddleItem riddle(int i, [String pack = 'base']) =>
    RiddleItem(id: 'r$pack$i', text: 'كلمة $i', others: const ['أ', 'ب', 'ج', 'د', 'هـ'], clues: const ['1', '2', '3', '4'], pack: pack);

PairItem pair(int i, [String pack = 'base']) => PairItem(
  id: 'm$pack$i',
  ask: 'وش تختار؟',
  sides: [
    PairSide(emoji: '🏠', text: 'بيت', traits: [i.isEven ? 'home' : 'calm'], says: 'أ'),
    PairSide(emoji: '✈️', text: 'سفر', traits: [i.isEven ? 'out' : 'bold'], says: 'ب'),
  ],
  his: i % 2,
  why: 'لأني كذا',
  pack: pack,
);

/// A bank with enough of everything, and what [more] brings.
QuestionBank bank([Map<ContentKind, List<ContentItem>> more = const {}]) {
  final base = <ContentKind, List<ContentItem>>{
    ContentKind.trivia: [for (var i = 0; i < 60; i++) question(i)],
    ContentKind.proverbs: [for (var i = 0; i < 20; i++) proverb(i)],
    ContentKind.dialects: [for (var i = 0; i < 20; i++) question(i, pack: 'base', topic: 'dialect')],
    ContentKind.riddles: [for (var i = 0; i < 20; i++) riddle(i)],
    ContentKind.pairs: [for (var i = 0; i < 20; i++) pair(i)],
  };
  return QuestionBank({
    for (final MapEntry(key: kind, value: items) in base.entries) kind: [...items, ...?more[kind]],
  });
}

typedef Table = ({ProviderContainer box, SoloController game, SoloState Function() now});

/// An evening that has just begun.
Table evening(
  int seed, {
  RivalForm form = RivalForm.serious,
  SoloLength length = SoloLength.normal,
  String pack = 'base',
  QuestionBank? of,
  Set<SoloRound> off = const {},
}) {
  final box = ProviderContainer(overrides: [soloProvider.overrideWith(() => SoloController(random: Random(seed)))]);
  final game = box.read(soloProvider.notifier)..start(me: me, form: form, length: length, bank: of ?? bank(), pack: pack, off: off);
  return (box: box, game: game, now: () => box.read(soloProvider)!);
}

/// Somebody of whom nothing is special: knows a little more than half of what
/// is asked, and is neither quick nor slow.
class Anybody {
  Anybody(this.rnd);
  final Random rnd;

  /// Plays a whole evening and returns by how much they won.
  int play(Table t) {
    final game = t.game;
    while (true) {
      final s = t.now();
      switch (s.phase) {
        case SoloPhase.intro:
          game.beginRound();
          _round(t);
          game.finishRound();
        case SoloPhase.board:
          if (s.isLast) game.payStakes();
          game.afterBoard();
        case SoloPhase.luck:
          game
            ..settle(game.spin())
            ..afterLuck();
        case SoloPhase.stakes:
          game.stake(roundTo10(s.mine * const [0, .25, .5][rnd.nextInt(3)]));
        case SoloPhase.playing:
          fail('a round never ended');
        case SoloPhase.finished:
          return s.lead;
      }
    }
  }

  bool _knows(double chance) => rnd.nextDouble() < chance;

  void _round(Table t) {
    final game = t.game, mind = game.mind;
    for (var i = 0; i < t.now().round.steps; i++) {
      final s = t.now(), lead = s.lead;
      switch (s.round) {
        case SoloRound.quiz || SoloRound.dialect:
          final golden = s.round == SoloRound.quiz && i == s.round.steps - 1;
          final TriviaItem q;
          if (s.round == SoloRound.dialect) {
            q = game.drawDialects().first;
          } else {
            final (a, b) = game.offers(golden: golden);
            q = game.take(i.isEven ? (rnd.nextBool() ? a : b) : mind.choose(a, b));
          }
          final his = mind.answer(level: q.level, topic: q.category, lead: lead, seconds: s.seconds);
          final mine = _knows(const [.72, .56, .42][q.level - 1]), after = s.seconds * (.3 + rnd.nextDouble() * .35);
          int worth(bool right, double after) => right
              ? (SoloNumbers.quizPoints[q.level - 1] + SoloNumbers.quizPerSecond * (s.seconds - after).floor()) * (golden ? SoloNumbers.goldenTimes : 1)
              : 0;
          game.score(mine: worth(mine, after), his: worth(his.right, his.after), right: mine);
        case SoloRound.riddle:
          // Less time for a clue, and he takes more of the pot.
          final hurried = _knows((26 - mind.patience) / 26) ? 1 : 0;
          final at = _knows(.88) ? min(4, const [0, 1, 1, 2, 2, 3][rnd.nextInt(6)] + hurried) : 4;
          game.score(mine: SoloNumbers.riddlePot - at * SoloNumbers.riddleStep, his: at * SoloNumbers.riddleStep);
        case SoloRound.proverb:
          final his = mind.proverb(lead: lead, seconds: SoloNumbers.proverbSeconds), mine = _knows(.8);
          int worth(bool right, double after) =>
              right ? SoloNumbers.proverbPoints + SoloNumbers.proverbPerSecond * (SoloNumbers.proverbSeconds - after).floor() : 0;
          game.score(mine: worth(mine, 8 + rnd.nextDouble() * 12), his: worth(his.right, his.after));
        case SoloRound.mind:
          final won = _knows(.6 - .05 * s.form.index);
          game.score(mine: won ? SoloNumbers.mindPoints : 0, his: won ? 0 : SoloNumbers.mindPoints);
        case SoloRound.finger:
          final won = switch (i) {
            0 => 250 + rnd.nextInt(160) < (mind.reaction() ?? 9999),
            1 => _knows(.95 - .11 * s.form.index),
            2 => (rnd.nextInt(900) - 450).abs() < mind.misses().abs(),
            _ => 3 + rnd.nextDouble() * 4 > mind.holds(),
          };
          game.score(mine: won ? SoloNumbers.fingerPoints : 0, his: won ? 0 : SoloNumbers.fingerPoints);
      }
    }
  }
}

void main() {
  test('anybody beats the first of him mostly, and the last one hardly ever', () {
    const evenings = 400;
    final won = {
      for (final form in RivalForm.values)
        form:
            [
              for (var i = 0; i < evenings; i++)
                if (Anybody(Random(i)).play(evening(i, form: form)) > 0) i,
            ].length /
            evenings,
    };
    // ignore: avoid_print
    print(won.map((k, v) => MapEntry(k.name, v)));
    expect(won[RivalForm.calm], inInclusiveRange(.68, .85));
    expect(won[RivalForm.keen], inInclusiveRange(.52, .72));
    expect(won[RivalForm.serious], inInclusiveRange(.36, .56));
    expect(won[RivalForm.sharp], inInclusiveRange(.2, .4));
    expect(won[RivalForm.legend], inInclusiveRange(.06, .24));
  });

  test('an evening goes from round to round, and ends with the stakes', () {
    final t = evening(3, length: SoloLength.normal), game = t.game;
    expect(t.now().plan, hasLength(SoloNumbers.normalRounds));
    expect(t.now().plan.toSet(), hasLength(SoloNumbers.normalRounds), reason: 'nothing twice while there is something else');
    final phases = <SoloPhase>[];
    void go(int mine, int his) {
      phases.add(t.now().phase);
      game.beginRound();
      final got = game.score(mine: mine, his: his);
      expect(got, (mine: mine * t.now().timesFor(Side.me), his: his * t.now().timesFor(Side.him)));
      game.finishRound();
      expect(t.now().phase, SoloPhase.board);
      expect((t.now().log.last.mine, t.now().log.last.his), (got.mine, got.his));
      if (!t.now().isLast) game.afterBoard();
    }

    go(100, 50);
    expect(t.now().phase, SoloPhase.intro);
    go(0, 200);
    expect((t.now().phase, t.now().spinner), (SoloPhase.luck, Side.me), reason: 'whoever is behind turns the wheel');
    game.settle(Luck.twice);
    game.afterLuck();
    expect((t.now().timesFor(Side.me), t.now().timesFor(Side.him)), (2, 1));
    go(100, 0);
    expect((t.now().mine, t.now().his, t.now().boost), (300, 250, null));
    go(10, 0);
    expect((t.now().phase, t.now().spinner), (SoloPhase.luck, Side.him));
    game.settle(Luck.swap);
    expect((t.now().mine, t.now().his), (250, 310));
    game.afterLuck();
    expect(t.now().phase, SoloPhase.stakes);
    game.stake(120);
    expect((t.now().phase, t.now().isLast, t.now().timesFor(Side.me), t.now().timesFor(Side.him)), (SoloPhase.intro, true, 2, 2));
    game.beginRound();
    expect(game.score(mine: 50, his: 10), (mine: 100, his: 20));
    expect(t.now().marks, [Side.me]);
    game.finishRound();
    final his = t.now().stakes[Side.him]!;
    expect(game.stakesPay, (mine: 120, his: -his));
    game.payStakes();
    expect((t.now().mine, t.now().his), (470, 330 - his));
    game.afterBoard();
    expect(t.now().phase, SoloPhase.finished);
    expect(t.now().log.map((l) => l.mine).fold(0, (a, b) => a + b), 470, reason: 'every point is in the log');
    expect(t.now().log.map((l) => l.his).fold(0, (a, b) => a + b), 330 - his);
    expect(t.box.read(soloRecordProvider).tally(RivalForm.serious).won, 1);
    game.quit();
    expect(t.box.read(soloProvider), isNull);
  });

  test('nobody falls below nothing', () {
    for (var seed = 0; seed < 60; seed++) {
      final t = evening(seed, form: RivalForm.values[seed % 5], length: SoloLength.values[seed % 3]);
      Anybody(Random(seed)).play(t);
      final s = t.now();
      expect(min(s.mine, s.his), greaterThanOrEqualTo(0), reason: 'seed $seed');
      expect(s.log.fold(0, (n, l) => n + l.mine), s.mine);
      expect(s.log.fold(0, (n, l) => n + l.his), s.his);
    }
  });

  test('two questions to pick from: about different things, one harder', () {
    final t = evening(5);
    for (var i = 0; i < 12; i++) {
      final (a, b) = t.game.offers();
      expect(a.category, isNot(b.category));
      expect(a.level, isNot(b.level));
      expect([a.level, b.level], contains(1), reason: 'the first round is an easy one');
      expect(t.game.take(a), a);
    }
    final (a, b) = evening(6).game.offers(golden: true);
    expect((a.level, b.level), (3, 3));
    expect(a.category, isNot(b.category));
  });

  test('a pack brings its own rounds and questions', () {
    final football = bank({
      ContentKind.trivia: [for (var i = 0; i < 12; i++) question(i, pack: 'football', topic: 'football')],
      ContentKind.riddles: [for (var i = 0; i < 12; i++) riddle(i, 'football')],
      ContentKind.pairs: [for (var i = 0; i < 12; i++) pair(i, 'football')],
    });
    final t = evening(1, pack: 'football', of: football);
    expect(t.now().plan.toSet(), {SoloRound.quiz, SoloRound.riddle, SoloRound.mind, SoloRound.finger});
    for (var i = 0; i < 5; i++) {
      final (a, b) = t.game.offers();
      expect((a.pack, b.pack), ('football', 'football'));
      expect(a.level, isNot(b.level), reason: 'all about the same thing, so one is harder');
      t.game.take(b);
    }
    expect(t.game.drawRiddles().map((r) => r.pack).toSet(), {'football'});
    expect(t.game.drawPairs().map((r) => r.pack).toSet(), {'football'});
    // Too little of its own: everything comes in.
    final little = bank({
      ContentKind.trivia: [question(1, pack: 'food', topic: 'food'), question(2, pack: 'food', topic: 'food')],
    });
    expect(SoloController.roundsFor(little, 'food', const Remote()), SoloRound.values);
  });

  test('the set-up offers the rounds that the card of the pack names', () {
    ContentPack pack(Set<String> has) => ContentPack(id: 'eid', name: 'العيد', emoji: '🎊', has: has);
    List<SoloRound> offered(Set<String> has) => SoloRound.offered(const Remote(), theme: pack(has));
    expect(offered({'trivia', 'riddles', 'pairs', 'dares'}).toSet(), {SoloRound.quiz, SoloRound.riddle, SoloRound.mind, SoloRound.finger});
    expect(offered({'trivia'}), SoloRound.values, reason: 'too little of its own');
    expect(SoloRound.offered(const Remote()), SoloRound.values);
  });

  test('rounds can be left out, but not all of them', () {
    expect(evening(1, off: {...SoloRound.values}..remove(SoloRound.mind)).now().plan.toSet(), {SoloRound.mind});
    expect(evening(1, off: SoloRound.values.toSet(), length: SoloLength.long).now().plan.toSet(), SoloRound.values.toSet());
  });

  test('the words that are put among those of a proverb are not in it', () {
    final t = evening(2);
    for (final p in t.game.drawProverbs()) {
      expect(p.end, contains(' '), reason: 'one word is no puzzle');
      final stray = t.game.strayWords(p, 5);
      expect(stray.toSet(), hasLength(5));
      expect(stray.toSet().intersection(p.end.split(' ').toSet()), isEmpty);
    }
  });

  test('and they come from sayings of the same kind, as long as there are enough', () {
    final mothers = [
      for (var i = 0; i < 4; i++) ProverbItem(id: 'm$i', region: 'mothers', start: 'قالت الأم $i', end: 'سالفة$i طويلة$i', meaning: 'معنى', pack: 'base'),
    ];
    final said = {for (final p in mothers.skip(1)) ...p.end.split(' ')};
    final t = evening(2, of: bank({ContentKind.proverbs: mothers}));
    expect(said, containsAll(t.game.strayWords(mothers.first, 5)));
    expect(t.game.strayWords(mothers.first, 8).take(6), unorderedEquals(said), reason: 'then those of the others');
  });

  test('سلّوم finishes a proverb with the end of one that is not asked: he gives none away', () {
    for (var seed = 0; seed < 40; seed++) {
      final t = evening(seed), asked = t.game.drawProverbs();
      for (final p in asked) {
        final end = t.game.wrongEnd(p, asked);
        expect(end, contains(' '));
        expect([for (final a in asked) a.end], isNot(contains(end)));
      }
    }
    // Football goes with football.
    final pitch = [for (var i = 0; i < 6; i++) ProverbItem(id: 'k$i', region: 'pitch', start: 'الكورة $i', end: 'ملعب$i هدف$i', meaning: 'معنى', pack: 'base')];
    final t = evening(3, of: bank({ContentKind.proverbs: pitch}));
    expect(t.game.wrongEnd(pitch.first, pitch.take(5).toList()), pitch.last.end);
    expect(t.game.wrongEnd(pitch.first, pitch), startsWith('كلمة'), reason: 'none of its kind is left');
  });

  group('the record', () {
    test('two evenings won bring the next of him, and the next evening is against that one', () {
      var r = const SoloRecord();
      expect((r.rival, r.isOpen(RivalForm.keen), r.winsLeft(RivalForm.calm)), (RivalForm.calm, false, 2));
      r = r.finished(RivalForm.calm, mine: 900, his: 400).finished(RivalForm.calm, mine: 300, his: 700).finished(RivalForm.calm, mine: 300, his: 300);
      expect((r.rival, r.winsLeft(RivalForm.calm), r.tally(RivalForm.calm)), (RivalForm.calm, 1, (won: 1, lost: 1, drawn: 1)));
      r = r.finished(RivalForm.calm, mine: 1200, his: 400);
      expect((r.rival, r.isOpen(RivalForm.keen), r.isOpen(RivalForm.serious), r.best, r.played, r.won), (RivalForm.keen, true, false, 1200, 4, 2));
      // Back to the first one by choice: winning again does not move on.
      r = r.copyWith(against: RivalForm.calm).finished(RivalForm.calm, mine: 500, his: 400);
      expect(r.rival, RivalForm.calm);
    });

    test('comes back as it was, without what this version does not know', () {
      final r = const SoloRecord()
          .copyWith(length: SoloLength.long, pack: 'ramadan', off: {SoloRound.finger})
          .finished(RivalForm.calm, mine: 900, his: 400)
          .learned(pair(0).sides[0])
          .learned(pair(0).sides[0])
          .reacted(312)
          .reacted(400);
      final back = SoloRecord.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), r.toJson());
      expect((back.quickest, back.length, back.pack), (312, SoloLength.long, 'ramadan'));
      expect(back.traits, {'home': 2});
      expect(back.off, {SoloRound.finger});
      final odd = SoloRecord.fromJson({
        'tallies': {
          'calm': [1, 0, 0],
          'monster': [1, 1, 1],
          'keen': '?',
        },
        'traits': {'home': 1, 'wings': 4},
        'against': 'monster',
        'length': 'endless',
        'off': ['juggling', 'mind'],
      });
      expect((odd.tallies.length, odd.rival, odd.length), (1, RivalForm.calm, SoloLength.normal));
      expect(odd.traits, {'home': 1});
      expect(odd.off, {SoloRound.mind});
    });
  });

  test('the same evening again with the same luck', () {
    int play(int seed) => Anybody(Random(seed)).play(evening(seed));
    expect([for (var i = 0; i < 8; i++) play(i)], [for (var i = 0; i < 8; i++) play(i)]);
  });

  test('he learns what the player goes for', () {
    final mind = RivalMind(RivalForm.legend, Random(1));
    int right(Map<String, int> traits) => [
      for (var i = 0; i < 1000; i++)
        if (mind.guess(pair(0), traits) == 0) i,
    ].length;
    expect(right(const {}), inInclusiveRange(440, 560), reason: 'of a stranger he knows nothing');
    expect(right(const {'home': 12}), greaterThan(850));
    expect(right(const {'out': 12}), lessThan(150));
  });
}
