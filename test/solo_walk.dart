import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/party_store.dart';
import 'package:majlis/harbouq/widgets/rank_plate.dart';
import 'package:majlis/solo/solo_game.dart';
import 'package:majlis/solo/views/finger_games.dart';
import 'package:majlis/widgets/answer_slab.dart';
import 'package:majlis/widgets/slab.dart';

import 'phone.dart';

/// A phone that has these names on it from the last time.
PartyStore namesOf(List<Player> all) => PartyStore.memory()..keep(players: all);

/// Plays an evening against سلّوم the way a player does, on a [phone] that
/// writes down what is wrong with the screens.
class SoloWalk {
  SoloWalk(this.phone, this._box, {required this.bank, this.wins = true});
  final Phone phone;
  final ProviderContainer _box;
  final QuestionBank bank;

  /// Knows nearly all of it, or next to nothing.
  final bool wins;

  SoloState get _game => _box.read(soloProvider)!;

  Future<void> play() async {
    for (var steps = 0; _game.phase != SoloPhase.finished; steps++) {
      expect(steps, lessThan(120), reason: 'stuck after ${phone.screens.lastOrNull}');
      await _step();
    }
    await phone.wait(8);
    // A new rank lies over it all until it is tapped away.
    if (find.textContaining('مستوى').evaluate().isNotEmpty) {
      await phone.see('level up');
      await phone.tester.tapAt(const Offset(180, 300));
      await phone.wait(1);
    }
    if (phone.letters == 1) {
      final worth = phone.tester.getRect(find.byType(RankPlate)), him = phone.tester.getRect(find.byType(HostRow));
      expect(worth.bottom, lessThan(him.top), reason: 'what it was worth is seen without scrolling');
    }
    await phone.seeAll('winner');
  }

  /// Only the first round, with the scores after it.
  Future<void> round() async {
    while (_game.phase != SoloPhase.board) {
      await _step();
    }
    await _step();
  }

  Future<void> _step() async {
    final s = _game;
    switch (s.phase) {
      case SoloPhase.intro:
        if (s.index == 0 && s.marks.isEmpty && find.text('التحدّي!').evaluate().isEmpty) await phone.wait(1.5);
        if (find.text('التحدّي!').evaluate().isNotEmpty) {
          await phone.see('opening');
          await phone.press('يلا!');
        }
        await phone.wait(2);
        await phone.see('${s.round.name} intro');
        await phone.press('يلا!');
      case SoloPhase.playing:
        switch (s.round) {
          case SoloRound.quiz || SoloRound.dialect:
            await _quiz(s.round);
          case SoloRound.riddle:
            await _riddles();
          case SoloRound.proverb:
            await _proverbs();
          case SoloRound.mind:
            await _minds();
          case SoloRound.finger:
            await _fingers();
        }
      case SoloPhase.board:
        await phone.wait(2.5);
        await phone.see('board');
        final sealed = phone.button((l) => l == 'افتح الرهان');
        if (sealed.evaluate().isNotEmpty) {
          await phone.tap(sealed, then: 1);
          await phone.see('stakes open');
          await phone.wait(3);
          await phone.see('stakes paid');
        }
        await phone.tap(phone.button((l) => const {'الجولة الجاية', 'عجلة الحظ!', 'شوف الفايز'}.contains(l)));
      case SoloPhase.luck:
        await phone.wait(1.75);
        await phone.see('luck ${s.spinner.name}');
        if (s.spinner == Side.me) await phone.press('لفّ العجلة!', then: 0);
        await phone.wait(9);
        await phone.see('luck shown');
        await phone.press('الجولة الجاية');
      case SoloPhase.stakes:
        await phone.wait(1);
        await phone.see('stakes');
        final choices = find.byWidgetPredicate((w) => w is PressSlab && w.key is ValueKey<String>);
        if (choices.evaluate().isNotEmpty) await phone.tap(choices.at(2));
        await phone.see('stakes chosen');
        await phone.press('اختم رهاني');
      case SoloPhase.finished:
    }
  }

  Finder get _next => phone.button((l) => l.startsWith('اللي بعد') || l == 'المثل الجاي' || l == 'التحدي الجاي' || l == 'النتيجة');
  Finder get _slabs => find.byWidgetPredicate((w) => w is PressSlab && w.onTap != null && w.child is! SizedBox);

  Set<String> get _words => {for (final a in phone.tester.widgetList<AnswerSlab>(find.byType(AnswerSlab))) a.text};
  Finder _answer(String text) => find.descendant(of: find.byWidgetPredicate((w) => w is AnswerSlab && w.text == text), matching: find.byType(PressSlab));

  Future<void> _quiz(SoloRound round) async {
    final all = bank.of(round.deals!).cast<TriviaItem>();
    for (var i = 0; i < round.steps; i++) {
      if (round == SoloRound.quiz) {
        if (i.isEven) {
          await phone.see('offers ${i + 1}');
          await phone.tap(_slabs.at(i ~/ 2 % 2));
        } else {
          await phone.wait(.75);
          await phone.see('he picks ${i + 1}');
          await phone.wait(1.75);
        }
      }
      await phone.wait(1);
      await phone.see('question ${i + 1}');
      final words = _words, q = all.firstWhere((q) => {q.answer, ...q.wrong}.containsAll(words) && words.length == 1 + q.wrong.length);
      await phone.wait(2.0 * (i % 3));
      if (i == 3 && !wins) {
        await phone.wait(21);
      } else {
        await phone.tap(_answer(wins && i != 2 ? q.answer : q.wrong[1]), then: 2);
      }
      await phone.see('answered ${i + 1}');
      await phone.wait(2.5);
      if (q.fact != null) await phone.see('fact ${i + 1}');
      await phone.tap(_next);
    }
  }

  Future<void> _riddles() async {
    final all = bank.of(ContentKind.riddles);
    for (var i = 0; i < SoloRound.riddle.steps; i++) {
      await phone.wait(1);
      await phone.see('riddle ${i + 1}');
      final words = _words, r = all.firstWhere((r) => {r.text, ...r.others}.containsAll(words));
      switch (wins ? i : 3) {
        case 0:
          break;
        case 1:
          for (var k = 0; k < 2; k++) {
            await phone.tap(phone.button((l) => l.startsWith('تلميح')), then: 1.5);
          }
          await phone.see('riddle ${i + 1} hints');
        case 2:
          await phone.tap(_answer(r.others[2]), then: 1.5);
          await phone.see('riddle ${i + 1} wrong');
        default:
          for (final o in r.others.take(3)) {
            await phone.tap(_answer(o), then: 1.5);
          }
          await phone.see('riddle ${i + 1} nearly');
      }
      await phone.tap(_answer(!wins || i == 3 ? r.others.last : r.text), then: 3);
      await phone.see('riddle ${i + 1} over');
      await phone.wait(1);
      await phone.tap(_next);
    }
  }

  Finder _tile(String word) =>
      find.byWidgetPredicate((w) => w is PressSlab && w.onTap != null && w.child is Text && plain((w.child as Text).data!) == plain(word));

  Future<void> _proverbs() async {
    for (var i = 0; i < SoloRound.proverb.steps; i++) {
      await phone.wait(1);
      await phone.see('proverb ${i + 1}');
      final p = bank.of(ContentKind.proverbs).firstWhere((p) => find.text(p.start).evaluate().isNotEmpty);
      final own = {for (final w in p.end.split(' ')) plain(w)};
      if (i == 1) {
        final stray = find.byWidgetPredicate((w) => w is PressSlab && w.onTap != null && w.child is Text && !own.contains(plain((w.child as Text).data!)));
        await phone.tap(stray.first);
        await phone.see('proverb ${i + 1} slip');
      }
      if (i == 2 || !wins) {
        await phone.wait(32);
      } else {
        for (final w in p.end.split(' ')) {
          await phone.tap(_tile(w).first, then: .5);
        }
        await phone.wait(1);
      }
      await phone.see('proverb ${i + 1} over');
      await phone.wait(3.5);
      await phone.see('proverb ${i + 1} meaning');
      await phone.tap(_next);
    }
  }

  Future<void> _minds() async {
    for (var i = 0; i < SoloRound.mind.steps; i++) {
      await phone.wait(1);
      await phone.see('mind ${i + 1}');
      await phone.wait(1);
      await phone.see('mind ${i + 1} ready');
      await phone.tap(_slabs.at(i % 2), then: .5);
      if (i < 2) await phone.see('mind ${i + 1} picked');
      await phone.wait(1.5);
      await phone.see('mind ${i + 1} shown');
      await phone.wait(2.25);
      await phone.see('mind ${i + 1} said');
      await phone.tap(_next);
    }
  }

  Future<void> _fingers() async {
    final tester = phone.tester;
    Future<void> until(bool Function() there, {double most = 16}) async {
      for (var t = 0.0; t < most && !there(); t += .05) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(there(), isTrue, reason: 'waited too long on: ${phone.screens.last}');
    }

    bool says(String text) => find.text(text).evaluate().isNotEmpty;
    for (var i = 0; i < SoloRound.finger.steps; i++) {
      await phone.wait(1);
      if (find.byType(QuickFinger).evaluate().isNotEmpty) {
        await phone.see('quick');
        final finger = await tester.startGesture(tester.getCenter(find.byType(QuickFinger)));
        await phone.wait(.5);
        await phone.see('quick armed');
        await until(() => says('ارفع!') || _next.evaluate().isNotEmpty);
        await phone.see('quick go');
        await finger.up();
      } else if (find.byType(RingHats).evaluate().isNotEmpty) {
        await phone.see('ring shown');
        await phone.wait(1.75);
        await phone.see('ring moving');
        await until(() => says('وين الخاتم؟') && find.text('لا ترمش!').evaluate().isEmpty);
        await phone.wait(.5);
        await phone.see('ring asked');
        await tester.tapAt(tester.getCenter(find.byType(RingHats)) + const Offset(0, 46));
        await phone.wait(1);
        await phone.see('ring picked');
      } else if (find.byType(FiveSeconds).evaluate().isNotEmpty) {
        await phone.see('five');
        await phone.press('ابدأ', then: 1.25);
        await phone.see('five running');
        await phone.wait(3.5);
        await phone.see('five hidden');
        await phone.press('وقّف!');
        await phone.see('five stopped');
      } else {
        await phone.see('bomb');
        final finger = await tester.startGesture(tester.getCenter(find.byType(HoldBomb)));
        await phone.wait(2.25);
        await phone.see('bomb lit');
        await phone.wait(.75);
        await finger.up();
        await phone.wait(.75);
        await phone.see('bomb left');
      }
      await until(() => _next.evaluate().isNotEmpty);
      await phone.wait(1.5);
      await phone.see('finger ${i + 1} over');
      await phone.tap(_next);
    }
  }
}
