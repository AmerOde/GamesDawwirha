import 'dart:convert';
import 'dart:math';

import 'package:majlis/content/check/rules.dart';
import 'package:majlis/harbouq/daily/harbouq_daily.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/games/cipher.dart';
import 'package:majlis/harbouq/games/eagle_eye.dart';
import 'package:majlis/harbouq/games/liar.dart';
import 'package:majlis/harbouq/games/mix.dart';
import 'package:majlis/harbouq/games/safe.dart';
import 'package:majlis/harbouq/games/threads.dart';
import 'package:majlis/harbouq/games/witness.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/make/liar_maker.dart';
import 'package:majlis/harbouq/make/mixer.dart';
import 'package:majlis/harbouq/make/safe_maker.dart';
import 'package:majlis/harbouq/make/scene_maker.dart';
import 'package:majlis/harbouq/make/threads_maker.dart';
import 'package:majlis/harbouq/make/witness_maker.dart';
import 'package:majlis/harbouq/scene/place.dart';
import 'package:majlis/harbouq/scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';

import 'content_helpers.dart';

/// What is written down reads back as the same thing, and passes every check
/// of a content file.
void _readsBack(Map<String, dynamic> json) {
  final again = MixItem.fromJson(jsonDecode(jsonEncode(json)) as Map<String, dynamic>);
  expect(jsonEncode((again.inner as dynamic).toJson()), jsonEncode(json));
}

void main() {
  late final Pools pools;
  setUpAll(() async => pools = await Pools.load(Files()));

  test('every game at every grade: it can be made, it can be solved, and its words fit', () {
    for (final game in HarbouqGame.puzzles) {
      for (var grade = 1; grade <= Mixer.top; grade++) {
        for (var seed = 0; seed < (game == HarbouqGame.threads ? 6 : 20); seed++) {
          final item = Mixer(Random(seed * 100 + grade), pools).make(game, grade, id: 'x', turn: seed);
          expect(item.game, game);
          expect(item.seconds, greaterThanOrEqualTo(60));
          expect(item.explanation, isNotEmpty);
          expect(item.hints, isNotEmpty, reason: '$game $grade: nothing for the lens');
          // What nobody wrote keeps to the rules for what somebody writes.
          expect(mistakesIn(item, hasAsset: (_) => true), isEmpty, reason: '$game $grade $seed');
          for (final (field, text) in textsIn((item.inner as dynamic).toJson())) {
            expect(text.length, lessThanOrEqualTo(textLimits['harbouq']![field] ?? 999), reason: '$field: $text');
          }
          switch (item.inner) {
            case final EyePuzzle p:
              expect(p.changes, isNotEmpty);
              expect(p.scene.things.length, lessThanOrEqualTo(Mixer.most[p.scene.place]!));
              _readsBack(p.toJson());
            case final WitnessPuzzle p:
              expect(p.asks.every(p.fits), isTrue);
              _readsBack(p.toJson());
            case final LiarPuzzle p:
              _readsBack(p.toJson());
            case final SafePuzzle p:
              expect(p.solutions, [p.code]);
              _readsBack(p.toJson());
            case final ThreadsPuzzle p:
              expect(p.solutions.length, 1);
              _readsBack(p.toJson());
            case final CipherPuzzle p:
              expect(p.given.length, lessThan(p.letters.length));
              if (grade < 9) expect(p.words.every((w) => w.any((c) => p.given.contains(cipherKeyOf(c)))), isTrue, reason: p.text);
            case final other:
              fail('$other');
          }
        }
      }
    }
  });

  test('a run is the same for everybody with its seed, and gets harder', () {
    for (final game in [...HarbouqGame.puzzles, HarbouqGame.genius]) {
      final a = Run(game, 4711, pools), b = Run(game, 4711, pools), other = Run(game, 4712, pools);
      final texts = [for (var i = 0; i < 12; i++) a.at(i).explanation];
      // Made in any order: a friend may be further on.
      expect([for (var i = 11; i >= 0; i--) b.at(i).explanation].reversed, texts);
      expect([for (var i = 0; i < 12; i++) other.at(i).explanation], isNot(texts));
      expect([for (var i = 0; i < 40; i++) a.gradeOf(i)], orderedEquals([for (var i = 0; i < 40; i++) a.gradeOf(i)]..sort()));
      expect(Run.seedOf(a.id), 4711);
      if (game != HarbouqGame.genius) {
        expect({for (var i = 0; i < 12; i++) a.at(i).game}, {game});
        continue;
      }
      // All of the games, and never the same one twice in a row.
      final games = [for (var i = 0; i < 60; i++) a.at(i).game];
      expect(games.take(6).toSet(), HarbouqGame.puzzles.toSet());
      for (var i = 1; i < games.length; i++) {
        expect(games[i], isNot(games[i - 1]), reason: '$i');
      }
    }
  });

  test('a run: none of the written ones comes twice before all of them were there', () {
    final cipher = Run(HarbouqGame.cipher, 99, pools);
    expect({for (var i = 0; i < pools.ciphers.length; i++) cipher.at(i).explanation}.length, pools.ciphers.length);
    final liar = Run(HarbouqGame.liar, 99, pools);
    expect({for (var i = 0; i < pools.stories.length; i++) liar.at(i * 3).explanation}.length, pools.stories.length);
  });

  test('a day: five challenges of five games, the same ones every time it is opened', () {
    String told(HarbouqLevel l) => l.items.map((i) => '${i.game.id} ${i.explanation}').join('\n');
    final days = <String>{};
    for (var d = DateTime(2026, 12, 20); d.isBefore(DateTime(2027, 2, 20)); d = DateTime(d.year, d.month, d.day + 1)) {
      final day = dayKey(d), level = buildDaily(day, pools);
      expect(level.items.map((i) => i.game).toSet().length, 5, reason: '$day');
      expect(told(buildDaily(day, pools)), told(level));
      expect(days.add(told(level)), isTrue, reason: '$day is like another day');
    }
  });

  test('scenes: everything is in the picture and nothing hides anything', () {
    for (final place in ScenePlace.values) {
      for (var seed = 0; seed < 60; seed++) {
        final rnd = Random(seed), maker = SceneMaker(rnd), scene = maker.scene(place, 6 + seed % 5);
        expect(scene.things.every(scene.holds), isTrue, reason: '$place $seed');
        expect(SceneMaker.fits(scene), isTrue);
        expect(scene.things.map((t) => t.what).toSet().length, scene.things.length);
        final kinds = ([...ChangeKind.values]..shuffle(rnd)).take(3).toList(), changes = maker.changes(scene, kinds);
        if (changes == null) continue;
        expect(changes.map((c) => c.kind), kinds);
        for (final c in changes) {
          final before = scene.things[c.thing], after = c.apply(before);
          expect(after == before && c.kind != ChangeKind.extra, isFalse, reason: '$place $seed ${c.kind}');
        }
      }
    }
  });

  test('safes: one combination, whatever they are made of', () {
    for (var seed = 0; seed < 250; seed++) {
      final maker = SafeMaker(Random(seed));
      for (final safe in [
        maker.make(id: 'a', tries: 4 + seed % 2),
        maker.make(id: 'b', of: 8, pictures: true, tries: 4),
        maker.make(id: 'c', tries: 5, lie: true, blank: false),
        if (seed < 40) maker.make(id: 'd', length: 4, tries: 6, blank: seed.isEven),
      ]) {
        expect(safe.solutions, [safe.code]);
        expect(safe.guesses.length, safe.tries.length);
        _readsBack(safe.toJson());
      }
    }
  });

  test('liars: what they say leaves one way it can have been', () {
    for (var seed = 0; seed < 400; seed++) {
      final maker = LiarMaker(Random(seed));
      final p = maker.logic(id: 'a', count: 3 + seed % 2);
      expect(p.ways.length, 1);
      _readsBack(p.toJson());
      final place = ScenePlace.values[seed % ScenePlace.values.length];
      final q = maker.picture(id: 'b', place: place, things: 6 + seed % 3, count: 3 + seed % 2);
      expect(q.statements.where((s) => !s.claim!.seenIn(q.scene!)!).single.who, q.liar);
      _readsBack(q.toJson());
    }
  });

  test('threads: one way only, and no clue too many', () {
    for (var seed = 0; seed < 60; seed++) {
      final maker = ThreadsMaker(Random(seed));
      for (final p in [
        maker.make(id: 'a'),
        maker.make(id: 'b', count: 4),
        if (seed < 25) maker.make(id: 'c', count: 3, order: true),
        if (seed < 8) maker.make(id: 'd', count: 4, order: true),
      ]) {
        expect(p.solutions.length, 1);
        for (final c in p.clues) {
          expect(p.enough([...p.clues]..remove(c)), isFalse, reason: '$seed ${p.id}: ${p.words(c)}');
        }
        _readsBack(p.toJson());
      }
    }
  });

  test('witnesses: every question has one answer', () {
    for (var seed = 0; seed < 200; seed++) {
      final maker = WitnessMaker(Random(seed)), place = ScenePlace.values[seed % ScenePlace.values.length];
      final p = maker.scene(id: 'a', place: place, things: 7, look: 8, kinds: ([...AskKind.values.take(5)]..shuffle(Random(seed))).take(3).toList());
      expect(p.asks.every(p.fits), isTrue);
      expect(p.asks.length, 3);
      _readsBack(p.toJson());
      final q = maker.people(id: 'b', count: 3 + seed % 4, look: 8, asks: 2 + seed % 2);
      expect(q.asks.every(q.fits), isTrue);
      _readsBack(q.toJson());
    }
  });

  test('a safe says what it should', () {
    expect(SafeTry.of([1, 2, 3], [1, 3, 5]).says, (1, 1));
    expect(SafeTry.of([4, 6, 8], [1, 3, 5]).words(), 'ولا رقم صح');
    expect(
      Clue.fromJson({'clue': 'is', 'who': 1, 'has': 'p2'}).holds([
        [0, 1, 2],
        [0, 2, 1],
      ]),
      isTrue,
    );
    expect(Claim.of('took:1').kind, 'took');
  });
}
