import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/features/rounds/fingers/fingers_round_view.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/flip_card.dart';
import 'package:majlis/widgets/slab.dart';

import 'phone.dart';

/// Plays a whole سهرة the way a group does, on a [phone] that writes down
/// what is wrong with the screens.
class PartyWalk {
  PartyWalk(this.phone, {required this.roster, required this.settings, required this.bank, this.luck = 4});
  final Phone phone;
  final List<Player> roster;
  final GameSettings settings;
  final QuestionBank bank;

  /// The seed of the game's own luck.
  final int luck;

  late final _box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(luck)))]);
  GameState get _game => _box.read(gameProvider)!;
  int _turns = 0;

  Future<void> play() async {
    _box
        .read(gameProvider.notifier)
        .start(roster: roster, settings: settings, teams: {for (final p in roster) p.id: p.id.isOdd ? Team.coffee : Team.tea}, bank: bank);
    await phone.use(_box, const GameScreen(), () async {
      for (var steps = 0; _game.phase != GamePhase.finished; steps++) {
        expect(steps, lessThan(200), reason: 'stuck after ${phone.screens.lastOrNull}');
        await _step();
      }
      // The podium fills up first, and the drum rolls.
      await phone.wait(7);
      await phone.see('winner');
    });
  }

  Future<void> _step() async {
    final s = _game;
    switch (s.phase) {
      case GamePhase.roundIntro:
        // The poster lands, and what is written under it comes after that.
        await phone.wait(1.5);
        await phone.see('${s.round.name} intro');
        await phone.press('يلا!');
      case GamePhase.passPhone:
        await phone.see('pass the phone');
        await _ready();
      case GamePhase.turn:
        s.round == RoundType.actIt ? await _act() : await _question(s);
        _turns++;
      case GamePhase.playing:
        switch (s.round) {
          case RoundType.whoAmongUs:
            await _who();
          case RoundType.proverb:
            await _proverbs();
          default:
            await _fingers();
        }
      case GamePhase.roundScores:
        await phone.wait(2);
        await phone.see('scores');
        await _next();
      case GamePhase.wheel:
        // The دوّرها wheel opens on it first.
        await phone.wait(2);
        await phone.see('wheel');
        await phone.press('لفّ العجلة!', then: 8);
        await phone.see('wheel dare');
        final skip = phone.button((l) => l.startsWith('أعفيني'));
        // One dare lets them off: there is nothing to skip.
        await phone.tap(_turns.isOdd && skip.evaluate().isNotEmpty ? skip : phone.button((l) => l == 'سوّيتها ✅' || l == 'سلمت! 🎉'));
        await phone.see('wheel done');
        await phone.press('الجولة الجاية');
      case GamePhase.duel:
        await phone.wait(2);
        await phone.see('duel');
        await phone.press('جاهزين ⚔️', then: 3);
        await phone.see('duel question');
        await phone.tap(find.text(s.trivia!.answer).last, then: 5);
        await phone.see('duel over');
        await phone.press('الجولة الجاية');
      case GamePhase.bet:
        await phone.wait(2);
        await phone.see('bets');
        await phone.press('يلا نراهن');
        for (var i = 0; i < roster.length; i++) {
          await phone.see('bet hand over');
          await _ready();
          await phone.see('bet');
          await phone.tap(s.isTeams ? find.text(Team.values[i % 2].label).last : find.byType(PlayerPick).at(i));
          final stakes = find.byWidgetPredicate((w) => w is PressSlab && w.key != null);
          if (stakes.evaluate().isNotEmpty) await phone.tap(stakes.last);
          await phone.see('bet chosen');
          await phone.press('راهنت 🤫');
        }
      case GamePhase.betReveal:
        await phone.wait(4);
        await phone.see('bets shown');
        await phone.press('شوف الفايز 👑');
      case GamePhase.finished:
    }
  }

  Future<void> _act() async {
    await phone.see('act ready');
    await phone.press('جاهز! ابدأ', then: 3);
    await phone.see('act word');
    await phone.press('صح ✅');
    await phone.see('act next word');
    await phone.press('تخطّي ⏭️');
    await phone.wait(60);
    await phone.see('act done');
    await _next();
  }

  Future<void> _question(GameState s) async {
    final q = s.trivia!;
    await phone.see('${s.round.name} card');
    await phone.tap(find.byType(FlipCard), then: 2);
    await phone.see('${s.round.name} question');
    switch (_turns % 3) {
      case 0:
        await phone.tap(find.text(q.answer).last, then: 3);
      case 1:
        await phone.tap(find.text(q.wrong.first).last, then: 3);
      default:
        await phone.wait(17);
    }
    await phone.see('${s.round.name} answered');
    await _next();
  }

  Future<void> _who() async {
    for (var q = 0; q < 3; q++) {
      await phone.see('who question');
      await phone.press('يلا نصوّت 🗳️');
      for (var v = 0; v < roster.length; v++) {
        await phone.see('who hand over');
        await _ready();
        await phone.see('who vote');
        await phone.tap(find.byType(PlayerPick).at((v + q) % min(2, roster.length - 1)), then: 2);
      }
      await phone.see('who all in');
      await phone.press('اكشف الفضيحة 🥁', then: 12);
      await phone.see('who shown');
      await _next();
    }
  }

  Future<void> _proverbs() async {
    for (var i = 0; _game.phase == GamePhase.playing; i++) {
      await phone.see('proverb');
      await phone.press('اكشف الجواب');
      await phone.see('proverb end');
      await phone.tap(i == 2 ? find.byType(TextButton) : find.byType(PlayerPick).at(i % roster.length));
      await phone.see('proverb winner');
      await phone.tap(find.text('اشرح المثل'));
      await phone.see('proverb meaning');
      await _next();
    }
  }

  /// Two fingers on the glass. The emulator can't do this, a test can.
  Future<void> _fingers() async {
    final tester = phone.tester;
    while (_game.phase == GamePhase.playing) {
      final arena = tester.getRect(find.byType(FingerArena));
      final one = await tester.startGesture(arena.center - const Offset(60, 40), pointer: 101);
      final two = await tester.startGesture(arena.center + const Offset(60, 40), pointer: 102);
      await phone.wait(2);
      await phone.see('fingers down');
      final game = tester.widget<FingerArena>(find.byType(FingerArena)).game;
      switch (game) {
        case FingerGame.reaction:
          await phone.wait(5);
          await one.up();
          await phone.wait(1);
          await two.up();
        case FingerGame.bomb:
          await one.up();
          await phone.wait(1);
          await two.up();
        case FingerGame.luck:
          await phone.wait(5);
          await one.up();
          await two.up();
      }
      await phone.wait(1);
      await phone.see('fingers won');
      await phone.press('إصبع مين؟ 👑');
      await phone.see('fingers whose');
      await phone.tap(find.byType(PlayerPick).first);
      await phone.see('fingers points');
      await _next();
    }
  }

  Future<void> _ready() => phone.tap(phone.button((l) => l.startsWith('أنا ')));
  Future<void> _next() => phone.tap(find.byType(BigButton).last);
}
