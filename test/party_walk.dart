import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/theme.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/features/rounds/fingers/fingers_round_view.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/flip_card.dart';

/// Plays a whole سهرة the way a group does, by what is on the screen, and
/// writes down in [problems] what would have stopped or annoyed them: a
/// button that is off the screen or under something else, and whatever runs
/// over its place. It goes on after a problem, to find them all in one go.
///
/// `SHOTS=<folder> flutter test …` also saves a picture of every screen
/// (without emoji: tests have no font for them).
class PartyWalk {
  PartyWalk(
    this.tester, {
    required this.roster,
    required this.settings,
    required this.bank,
    this.size = const Size(450, 800),
    this.bars = EdgeInsets.zero,
    this.letters = 1,
    this.luck = 4,
    this.name = 'party',
    this.onScreen,
  });

  final WidgetTester tester;
  final List<Player> roster;
  final GameSettings settings;
  final QuestionBank bank;

  /// The phone: its screen in dp, what the system's own bars take of it, and
  /// how much bigger than usual its letters are.
  final Size size;
  final EdgeInsets bars;
  final double letters;

  /// The seed of the game's own luck.
  final int luck;
  final String name;

  /// Hears about every screen, when it has settled.
  final void Function(String screen)? onScreen;

  final problems = <String>[];
  final screens = <String>[];
  late final _box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(luck)))]);
  GameState get _game => _box.read(gameProvider)!;
  final _whole = GlobalKey();
  static final _shots = Platform.environment['SHOTS'];
  int _turns = 0;

  Future<void> play() async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(top: bars.top, bottom: bars.bottom)
      ..viewPadding = FakeViewPadding(top: bars.top, bottom: bars.bottom);
    tester.platformDispatcher.textScaleFactorTestValue = letters;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    if (_shots != null) {
      // Pictures take real time, in which sounds and sensors would complain.
      for (final channel in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global', 'dev.fluttercommunity.plus/sensors/method']) {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
      }
    }
    _box
        .read(gameProvider.notifier)
        .start(roster: roster, settings: settings, teams: {for (final p in roster) p.id: p.id.isOdd ? Team.coffee : Team.tea}, bank: bank);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _whole,
        child: UncontrolledProviderScope(
          container: _box,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(),
            home: const Directionality(textDirection: TextDirection.rtl, child: GameScreen()),
          ),
        ),
      ),
    );
    await _wait(2);
    for (var steps = 0; _game.phase != GamePhase.finished; steps++) {
      expect(steps, lessThan(200), reason: 'stuck after ${screens.lastOrNull}');
      await _step();
    }
    await _wait(4);
    await _see('winner');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
    _box.dispose();
    _broken();
  }

  Future<void> _step() async {
    final s = _game;
    switch (s.phase) {
      case GamePhase.roundIntro:
        await _see('${s.round.name} intro');
        await _press('يلا!');
      case GamePhase.passPhone:
        await _see('pass the phone');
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
        await _wait(2);
        await _see('scores');
        await _next();
      case GamePhase.wheel:
        await _see('wheel');
        await _press('لفّ العجلة!', then: 6);
        await _see('wheel dare');
        _turns.isEven ? await _press('سوّيتها ✅') : await _tap(_button((l) => l.startsWith('أعفيني')));
        await _see('wheel done');
        await _press('الجولة الجاية');
      case GamePhase.duel:
        await _see('duel');
        await _press('جاهزين ⚔️', then: 3);
        await _see('duel question');
        await _tap(find.text(s.trivia!.answer).last, then: 3);
        await _see('duel over');
        await _press('الجولة الجاية');
      case GamePhase.bet:
        await _see('bets');
        await _press('يلا نراهن');
        for (var i = 0; i < roster.length; i++) {
          await _see('bet hand over');
          await _ready();
          await _see('bet');
          await _tap(s.isTeams ? find.text(Team.values[i % 2].label).last : find.byType(PlayerPick).at(i));
          final chips = find.byType(ChoiceChip);
          if (chips.evaluate().isNotEmpty) await _tap(chips.last);
          await _see('bet chosen');
          await _press('راهنت 🤫');
        }
      case GamePhase.betReveal:
        await _wait(4);
        await _see('bets shown');
        await _press('شوف الفايز 👑');
      case GamePhase.finished:
    }
  }

  Future<void> _act() async {
    await _see('act ready');
    await _press('جاهز! ابدأ', then: 3);
    await _see('act word');
    await _press('صح ✅');
    await _see('act next word');
    await _press('تخطّي ⏭️');
    await _wait(60);
    await _see('act done');
    await _next();
  }

  Future<void> _question(GameState s) async {
    final q = s.trivia!;
    await _see('${s.round.name} card');
    await _tap(find.byType(FlipCard), then: 2);
    await _see('${s.round.name} question');
    switch (_turns % 3) {
      case 0:
        await _tap(find.text(q.answer).last, then: 3);
      case 1:
        await _tap(find.text(q.wrong.first).last, then: 3);
      default:
        await _wait(17);
    }
    await _see('${s.round.name} answered');
    await _next();
  }

  Future<void> _who() async {
    for (var q = 0; q < 3; q++) {
      await _see('who question');
      await _press('يلا نصوّت 🗳️');
      for (var v = 0; v < roster.length; v++) {
        await _see('who hand over');
        await _ready();
        await _see('who vote');
        await _tap(find.byType(PlayerPick).at((v + q) % min(2, roster.length - 1)), then: 2);
      }
      await _see('who all in');
      await _press('اكشف الفضيحة 🥁', then: 4);
      await _see('who shown');
      await _next();
    }
  }

  Future<void> _proverbs() async {
    for (var i = 0; _game.phase == GamePhase.playing; i++) {
      await _see('proverb');
      await _press('اكشف الجواب');
      await _see('proverb end');
      await _tap(i == 2 ? find.byType(TextButton) : find.byType(PlayerPick).at(i % roster.length));
      await _see('proverb winner');
      await _tap(find.byType(OutlinedButton));
      await _see('proverb meaning');
      await _next();
    }
  }

  /// Two fingers on the glass. The emulator can't do this, a test can.
  Future<void> _fingers() async {
    while (_game.phase == GamePhase.playing) {
      final arena = tester.getRect(find.byType(FingerArena));
      final one = await tester.startGesture(arena.center - const Offset(60, 40), pointer: 101);
      final two = await tester.startGesture(arena.center + const Offset(60, 40), pointer: 102);
      await _wait(2);
      await _see('fingers down');
      final game = tester.widget<FingerArena>(find.byType(FingerArena)).game;
      switch (game) {
        case FingerGame.reaction:
          await _wait(5);
          await one.up();
          await _wait(1);
          await two.up();
        case FingerGame.bomb:
          await one.up();
          await _wait(1);
          await two.up();
        case FingerGame.luck:
          await _wait(5);
          await one.up();
          await two.up();
      }
      await _wait(1);
      await _see('fingers won');
      await _press('إصبع مين؟ 👑');
      await _see('fingers whose');
      await _tap(find.byType(PlayerPick).first);
      await _see('fingers points');
      await _next();
    }
  }

  Finder _button(bool Function(String label) test) => find.byWidgetPredicate((w) => w is BigButton && test(w.label));
  Future<void> _press(String label, {double then = 1}) => _tap(_button((l) => l == label), then: then);
  Future<void> _ready() => _tap(_button((l) => l.startsWith('أنا ')));
  Future<void> _next() => _tap(find.byType(BigButton).last);

  Future<void> _wait(double seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Presses [f] where a finger would. When something is in the way, that is
  /// a problem, and it is pressed all the same.
  Future<void> _tap(Finder f, {double then = 1}) async {
    final at = tester.getCenter(f);
    final wrong = !(bars.deflateRect(Offset.zero & size)).contains(at)
        ? 'off the screen'
        : !tester.hitTestOnBinding(at).path.any((h) => h.target == tester.renderObject(f))
        ? 'under something else'
        : null;
    if (wrong == null) {
      await tester.tapAt(at);
    } else {
      final w = f.evaluate().single.widget;
      final what = switch (w) {
        BigButton(:final label) => label,
        Text(:final data) => data,
        _ => '${w.runtimeType}',
      };
      problems.add('${screens.last}: «$what» is $wrong, at $at');
      _pressAnyway(f);
    }
    await tester.pump();
    await _wait(then);
    _broken();
  }

  void _pressAnyway(Finder f) {
    switch (f.evaluate().single.widget) {
      case final BigButton b:
        b.onPressed!();
      case final ButtonStyleButton b:
        b.onPressed!();
      case final PlayerPick p:
        p.onTap!();
      case final ChoiceChip c:
        c.onSelected!(true);
      default:
        final around = find.ancestor(of: f, matching: find.byType(GestureDetector)), inside = find.descendant(of: f, matching: find.byType(GestureDetector));
        tester.widget<GestureDetector>((inside.evaluate().isEmpty ? around : inside).first).onTap!();
    }
  }

  void _broken() {
    for (Object? e = tester.takeException(); e != null; e = tester.takeException()) {
      problems.add('${screens.lastOrNull ?? 'start'}: ${'$e'.split('\n').first}');
    }
  }

  Future<void> _see(String screen) async {
    screens.add(screen);
    _broken();
    onScreen?.call(screen);
    if (_shots == null) return;
    // The pictures on it are read from the disk: a moment for that.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    final image = await tester.runAsync(() => (_whole.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.5));
    final png = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    File('$_shots/${name}_${'${screens.length}'.padLeft(3, '0')}_${screen.replaceAll(' ', '_')}.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }
}
