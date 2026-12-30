import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/features/rounds/wheel/dare_wheel.dart';
import 'package:majlis/features/rounds/wheel/verdict_scroll.dart';
import 'package:majlis/features/rounds/wheel/wheel_spin.dart';
import 'package:majlis/features/rounds/wheel/wheel_view.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:majlis/widgets/pause_scope.dart';

import 'fonts.dart';
import 'party_helpers.dart';
import 'pause_test.dart' show away, goOn, veil;

DareItem _dare(String? kind, [int i = 0]) => DareItem(id: '$kind$i', emoji: '🎲', kind: kind, text: 'حكم $i', pack: 'base');

/// عجلة الحكم with its own luck, for the first of three players.
class _AtTheWheel {
  _AtTheWheel(this.tester, {int luck = 1, List<DareItem>? dares}) {
    game.start(
      roster: [for (var i = 0; i < 3; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
      settings: const GameSettings(length: GameLength.short, bets: false),
      teams: const {},
      bank: dares == null ? wholeBank : QuestionBank({for (final k in ContentKind.values) k: k == ContentKind.dares ? dares : wholeBank.of(k)}),
    );
    _random = Random(luck);
  }

  final WidgetTester tester;
  final box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(4)))]);
  late final Random _random;
  GameController get game => box.read(gameProvider.notifier);
  PlayerStats get stats => box.read(gameProvider)!.stats[1]!;

  Future<void> open() async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final s = box.read(gameProvider)!;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: box,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: PauseScope(
              child: WheelView(
                game: s.copyWith(phase: GamePhase.wheel, wheelPlayer: s.roster.first),
                random: _random,
              ),
            ),
          ),
        ),
      ),
    );
    await wait(tester, 2);
  }

  DareWheel get wheel => tester.widget(find.byType(DareWheel));
  double get turned => wheel.motion.turned;

  /// The dare that the pointer is on.
  DareItem get dare => wheel.dares[SpinPlan.under(turned, wheel.dares.length)];

  /// The dare that is written on the scroll.
  Finder get written => find.descendant(of: find.byType(VerdictScroll), matching: find.text(dare.text));

  Finder button(String start) => find.byWidgetPredicate((w) => w is BigButton && w.label.startsWith(start));

  Future<void> tap(Finder f) async {
    await tester.tap(f);
    await tester.pump();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    box.dispose();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  setUpAll(loadAppFonts);

  test('the wheel stops on the slice that was drawn, well inside it, whichever way it goes', () {
    final r = Random(3);
    for (var i = 0; i < 2000; i++) {
      final n = 1 + r.nextInt(12), target = r.nextInt(n), way = r.nextBool() ? 1 : -1, from = (r.nextDouble() - .5) * 40, slice = 2 * pi / n;
      final plan = SpinPlan.draw(slices: n, target: target, random: r, from: from, way: way, windUp: r.nextBool());
      expect(SpinPlan.under(plan.to, n), target);
      final edge = plan.to / slice % 1;
      expect(min(edge, 1 - edge), greaterThan(.19), reason: 'nobody may argue about the line between two slices');
      expect(way * (plan.to - plan.from), inInclusiveRange(5 * 2 * pi, 7 * 2 * pi + .01));
      expect([plan.angle(0), plan.angle(plan.still.toDouble()), plan.angle(1e6)], [closeTo(from, 1e-9), closeTo(plan.to, 1e-9), closeTo(plan.to, 1e-9)]);
    }
  });

  test('it gets slower and slower, and what it rolls back at the end stays on the slice', () {
    final plan = SpinPlan.draw(slices: 8, target: 5, random: Random(1));
    var last = double.infinity;
    for (var ms = plan.off + 100.0; ms < plan.there; ms += 100) {
      final speed = plan.angle(ms) - plan.angle(ms - 100);
      expect(speed, inExclusiveRange(0, last));
      last = speed;
    }
    for (var ms = plan.there; ms < plan.there + 600; ms += 10) {
      expect(SpinPlan.under(plan.angle(ms.toDouble()), 8), 5);
    }
  });

  test('the pointer lets every peg by once, leans the way they push it, and hangs still in the end', () {
    for (final way in [1, -1]) {
      final plan = SpinPlan.draw(slices: 8, target: 2, random: Random(6), from: -pi / 8, way: way), pointer = WheelPointer(), slice = pi / 4;
      var pegs = 0, most = 0.0, from = plan.angle(plan.off.toDouble());
      for (var ms = plan.off + 16.0; ms < plan.still + 2000; ms += 16) {
        final to = plan.angle(ms);
        pegs += pointer.follow(from: from, to: to, slice: slice, seconds: .016);
        from = to;
        most = max(most, way * pointer.lean);
      }
      final lines = ((plan.to / slice).floor() - (plan.angle(plan.off.toDouble()) / slice).floor()).abs();
      expect(pegs, inInclusiveRange(lines - 1, lines + 1));
      expect(most, inInclusiveRange(.2, .8));
      expect(pointer.lean, closeTo(0, .01));
    }
  });

  test('two dares of one kind are never next to each other, unless there is no other way', () {
    final r = Random(8);
    for (var i = 0; i < 1000; i++) {
      final n = 2 + r.nextInt(9), dares = [for (var d = 0; d < n; d++) _dare('kind${r.nextInt(5)}', d)], laid = apart(dares);
      expect(laid, unorderedEquals(dares));
      final most = {for (final d in dares) d.kind: dares.where((o) => o.kind == d.kind).length}.values.reduce(max);
      if (most > n ~/ 2) continue;
      for (var d = 0; d < n; d++) {
        expect(laid[d].kind, isNot(laid[(d + 1) % n].kind), reason: '${laid.map((d) => d.kind)}');
      }
    }
  });

  test('the wheel shows as many kinds as the pack has left, and gives no dare twice', () {
    for (final pack in ['base', 'family', 'youth', 'football', 'jordan', 'ramadan']) {
      final own = [
        for (final d in wholeBank.of(ContentKind.dares))
          if (d.pack == pack) d,
      ];
      for (var luck = 0; luck < 20; luck++) {
        final box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(luck)))]);
        final game = box.read(gameProvider.notifier)
          ..start(
            roster: [for (var i = 0; i < 3; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
            settings: GameSettings(pack: pack),
            teams: const {},
            bank: wholeBank,
          );
        final left = [...own];
        while (left.length >= PartyNumbers.wheelDares) {
          final wheel = game.drawDares(PartyNumbers.wheelDares), on = <String, int>{};
          for (final d in wheel) {
            expect(left.remove(d), isTrue, reason: '${d.id} of $pack');
            on[d.sign] = (on[d.sign] ?? 0) + 1;
          }
          expect(wheel, hasLength(PartyNumbers.wheelDares));
          final most = on.values.reduce(max);
          expect(
            [
              for (final d in left)
                if ((on[d.sign] ?? 0) < most - 1) d.id,
            ],
            isEmpty,
            reason: '$pack: $on',
          );
        }
        box.dispose();
      }
    }
  });

  test('every kind has its picture, and every dare of the app has a kind', () {
    for (final kind in DareItem.kinds.keys) {
      expect(File(GameArt.dare(kind)!).existsSync(), isTrue, reason: kind);
    }
    expect([
      for (final d in wholeBank.of(ContentKind.dares))
        if (GameArt.dare(d.kind) == null) d.id,
    ], isEmpty);
    expect((GameArt.dare(null), GameArt.dare('x')), (null, null));
  });

  testWidgets('the dare under the pointer is the one on the scroll; doing it is free', (tester) async {
    for (var luck = 1; luck <= 4; luck++) {
      final w = _AtTheWheel(tester, luck: luck);
      await w.open();
      expect(find.byType(VerdictScroll), findsNothing);
      await w.tap(w.button('لفّ العجلة!'));
      await wait(tester, 3);
      expect(find.byType(VerdictScroll), findsNothing, reason: 'it is still turning');
      await wait(tester, 5);
      expect(w.written, findsOneWidget);
      expect(find.text('الحكم على لاعب 1'), findsOneWidget);
      await w.tap(w.button(w.dare.kind == 'pardon' ? 'سلمت' : 'سوّيتها'));
      await wait(tester, 2);
      expect((w.stats.score, w.stats.daresDone, w.stats.daresSkipped), (0, 1, 0));
      expect(w.button('الجولة الجاية').hitTestable(), findsOneWidget);
      await w.close();
    }
  });

  testWidgets('the picture that flies to the scroll is the one from the wheel, ready to be shown all the way', (tester) async {
    final w = _AtTheWheel(tester);
    await w.open();
    await w.tap(w.button('لفّ'));
    await wait(tester, 5);
    // Another width would be read from the file again, and not be there meanwhile.
    final widths = <int?>{}, sizes = <double>{};
    for (var ms = 0; ms < 2400; ms += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      for (final e in find.byType(DarePicture).evaluate()) {
        sizes.add((e.widget as DarePicture).size);
        for (final i in tester.widgetList<Image>(find.descendant(of: find.byWidget(e.widget), matching: find.byType(Image)))) {
          widths.add((i.image as ResizeImage).width);
        }
      }
    }
    expect(sizes.length, greaterThan(5), reason: 'it did fly');
    expect(widths, hasLength(1));
    await w.close();
  });

  testWidgets('it slows down evenly on a phone that drops frames too', (tester) async {
    final w = _AtTheWheel(tester);
    await w.open();
    await w.tap(w.button('لفّ'));
    await wait(tester, 1);
    var last = w.wheel.motion.speed;
    expect(last, greaterThan(9), reason: 'fast enough to be a blur');
    for (final ms in [
      for (var i = 0; i < 16; i++) ...[16, 50, 16, 100],
    ]) {
      await tester.pump(Duration(milliseconds: ms));
      expect(w.wheel.motion.speed, inInclusiveRange(0, last));
      last = w.wheel.motion.speed;
    }
    await wait(tester, 3);
    expect(w.wheel.motion.speed, 0);
    await w.close();
  });

  testWidgets('«أعفيني» costs its points, once', (tester) async {
    final w = _AtTheWheel(tester, dares: [for (var i = 0; i < 8; i++) _dare('sing', i)]);
    w.game.recordTrivia(correct: true, secondsLeft: 10, millis: 5000);
    final before = w.stats.score;
    await w.open();
    await w.tap(w.button('لفّ العجلة!'));
    await wait(tester, 8);
    final skip = w.button('أعفيني (−${PartyNumbers.skipDareCost})');
    final again = tester.widget<BigButton>(skip).onPressed!;
    await w.tap(skip);
    again();
    await wait(tester, 2);
    expect((w.stats.score, w.stats.daresDone, w.stats.daresSkipped), (max(0, before - PartyNumbers.skipDareCost), 0, 1));
    expect(find.text('انعفى −${PartyNumbers.skipDareCost}'), findsOneWidget);
    await w.close();
  });

  testWidgets('who is let off has nothing to do and nothing to pay for', (tester) async {
    final w = _AtTheWheel(tester, dares: [for (var i = 0; i < 8; i++) _dare('pardon', i)]);
    await w.open();
    await w.tap(w.button('لفّ العجلة!'));
    await wait(tester, 8);
    expect((w.button('أعفيني').evaluate().length, w.button('سوّيتها').evaluate().length), (0, 0));
    await w.tap(w.button('سلمت'));
    expect((w.stats.score, w.stats.daresSkipped), (0, 0));
    await w.close();
  });

  testWidgets('a dare without a kind, or of one that this version does not know, shows its emoji', (tester) async {
    final w = _AtTheWheel(tester, dares: [for (var i = 0; i < 8; i++) _dare(i.isEven ? null : 'juggle', i)]);
    await w.open();
    expect(find.descendant(of: find.byType(DareWheel), matching: find.text('🎲')), findsNWidgets(8));
    await w.tap(w.button('لفّ العجلة!'));
    await wait(tester, 8);
    expect(w.written, findsOneWidget);
    await w.close();
  });

  testWidgets('a finger turns it, and a flick lets it go, the way the finger went', (tester) async {
    for (final way in [1, -1]) {
      final w = _AtTheWheel(tester);
      await w.open();
      final box = tester.getRect(find.byType(DareWheel)), hub = box.topLeft + DareWheel.hub * (box.width / DareWheel.size.width);
      final over = hub - Offset(0, DareWheel.radius * .8 * box.width / DareWheel.size.width);

      // Slowly: it follows, and stays where it is left.
      final before = w.turned;
      final finger = await tester.startGesture(over);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(way * 4.0, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await finger.up();
      await wait(tester, 2);
      expect(way * (w.turned - before), inInclusiveRange(.1, .6));
      expect(w.button('لفّ العجلة!'), findsOneWidget, reason: 'that was no spin');

      final still = w.turned;
      await tester.flingFrom(over, Offset(way * 80, 0), 1500);
      await wait(tester, 8);
      expect(way * (w.turned - still), greaterThan(4 * 2 * pi));
      expect(w.written, findsOneWidget);
      await w.close();
    }
  });

  testWidgets('a call while it turns: it stands still and goes on after «كمّلوا»', (tester) async {
    final w = _AtTheWheel(tester);
    await w.open();
    await w.tap(w.button('لفّ العجلة!'));
    await wait(tester, 2);
    await away(tester, const Duration(minutes: 2));
    expect(veil, findsOneWidget);
    await wait(tester, 1);
    final at = w.turned;
    await wait(tester, 9);
    expect((w.turned, find.byType(VerdictScroll).evaluate().length), (at, 0));
    await w.tap(goOn);
    await wait(tester, 6);
    expect(w.written, findsOneWidget);
    await w.close();
  });

  testWidgets('whoever wants no animations gets the dare at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final w = _AtTheWheel(tester);
    await w.open();
    await w.tap(w.button('لفّ العجلة!'));
    await wait(tester, 1);
    expect(w.written, findsOneWidget);
    await w.tap(w.button(w.dare.kind == 'pardon' ? 'سلمت' : 'سوّيتها'));
    await wait(tester, 1);
    expect(w.button('الجولة الجاية').hitTestable(), findsOneWidget);
    await w.close();
  });
}
