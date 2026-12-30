import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/features/rounds/who/who_count.dart';
import 'package:majlis/features/rounds/who/who_front_page.dart';
import 'package:majlis/features/rounds/who/who_show.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/background_theme.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/night_background.dart';

import 'fonts.dart';
import 'long_texts.dart';
import 'party_helpers.dart';
import 'pause_test.dart' show away, goOn, veil;
import 'phone.dart';

/// Any vote a group can come up with: nobody votes for themselves.
Map<int, int> _anyVotes(Random r) {
  final n = 3 + r.nextInt(8);
  return {for (var v = 0; v < n; v++) v: (v + 1 + r.nextInt(n - 1)) % n};
}

void main() {
  setUpAll(loadAppFonts);

  test('the votes come out as they were cast, and the last one always decides', () {
    final r = Random(1);
    for (var i = 0; i < 400; i++) {
      final counts = GameController.tallyVotes(_anyVotes(r)).counts, order = countingOrder(counts, r), most = counts.values.reduce(max);
      expect({for (final id in counts.keys) id: order.where((o) => o == id).length}, counts);
      expect(counts[order.last], most);
      // Level by level: nobody is ever more than one vote ahead of who can still catch up.
      final soFar = <int, int>{};
      for (final id in order) {
        soFar[id] = (soFar[id] ?? 0) + 1;
        for (final other in counts.keys) {
          final now = soFar[other] ?? 0;
          expect(now >= soFar[id]! - 1 || now == counts[other], isTrue, reason: '$order');
        }
      }
    }
  });

  test('everything happens in its order, and it never takes long', () {
    final r = Random(2);
    for (var i = 0; i < 200; i++) {
      for (final quick in [false, true]) {
        final counts = GameController.tallyVotes(_anyVotes(r)).counts, plan = CountPlan.draw(counts, r, quick: quick);
        final times = [
          CountPlan.down,
          CountPlan.search,
          CountPlan.search + CountPlan.secondLight,
          for (var v = 0; v < plan.open; v++) plan.out(v),
          plan.last,
          plan.spin,
          plan.end,
        ];
        expect(times, [...times]..sort());
        expect(plan.hit(plan.open - 1), lessThan(plan.last));
        expect(plan.end, lessThan(quick ? 8000 : 9000));
        // What the faces show just before the last vote: all of them but that one.
        for (final MapEntry(key: id, value: n) in counts.entries) {
          expect(plan.votes(id, plan.last.toDouble()), n - (id == plan.order.last ? 1 : 0));
        }
        for (var v = 0; v < plan.open; v++) {
          final t = plan.hit(v).toDouble(), ahead = plan.ahead(v), most = plan.votes(ahead.first, t);
          expect({
            for (final id in counts.keys)
              if (plan.votes(id, t) == most) id,
          }, ahead.toSet());
          expect(counts.keys.every((id) => plan.votes(id, t) <= most), isTrue);
        }
      }
    }
  });

  Finder button(String start) => find.byWidgetPredicate((w) => w is BigButton && w.label.startsWith(start));

  /// Everybody votes, up to the box that waits. The first two get the votes.
  Future<void> vote(Party p) async {
    await p.tap(button('يلا نصوّت'));
    await wait(p.tester, 1);
    for (var v = 0; v < p.state!.roster.length; v++) {
      await p.tap(button('أنا '));
      await wait(p.tester, 1);
      await p.tap(find.byType(PlayerPick).first);
      await wait(p.tester, 2);
    }
  }

  Future<Party> atTheBox(WidgetTester tester) async {
    final p = Party(tester, RoundType.whoAmongUs, players: 4)..game.beginRound();
    await p.open();
    await vote(p);
    return p;
  }

  testWidgets('the box opens when they say so, the votes count at once, and the page comes at the end', (tester) async {
    final p = await atTheBox(tester);
    expect(tester.widget<NightBackground>(find.byType(NightBackground)).scene, GameScene.stage);
    await wait(tester, 20);
    expect(find.text('كل الأصوات وصلت!'), findsOneWidget, reason: 'it waits as long as they do');
    int points() => p.state!.stats.values.fold(0, (sum, s) => sum + s.score);
    expect(points(), 0);

    await p.tap(button('اكشف الفضيحة'));
    expect(points(), 3 * PartyNumbers.whoPoints, reason: 'whatever happens to the show');
    await wait(tester, 5);
    expect(find.byType(WhoFrontPage), findsNothing);
    // A second press on the button that has just gone does nothing.
    expect(points(), 3 * PartyNumbers.whoPoints);
    await wait(tester, 7);
    expect(find.byType(WhoFrontPage), findsOneWidget);
    expect(find.text('أخبار القعدة'), findsOneWidget);
    expect(find.text('لاعب 1'), findsWidgets);
    expect(find.text('3'), findsOneWidget, reason: 'three of the four voted for the first one');

    await p.tap(button('السؤال الجاي'));
    await wait(tester, 1);
    expect(button('يلا نصوّت'), findsOneWidget);
    await p.close();
  });

  testWidgets('a call in the middle of the count: the votes wait in the air', (tester) async {
    final p = await atTheBox(tester);
    await p.tap(button('اكشف الفضيحة'));
    await wait(tester, 3);
    await away(tester, const Duration(minutes: 2));
    expect(veil, findsOneWidget);
    await wait(tester, 12);
    expect(find.byType(WhoFrontPage), findsNothing);
    await p.tap(goOn);
    await wait(tester, 9);
    expect(find.byType(WhoFrontPage), findsOneWidget);
    await p.close();
  });

  testWidgets('from the second question on a touch goes straight to the last vote', (tester) async {
    final p = await atTheBox(tester);
    Future<double> show({required bool touch}) async {
      await p.tap(button('اكشف الفضيحة'));
      await wait(tester, 1);
      if (touch) await tester.tapAt(tester.getCenter(find.byType(WhoShow)));
      var took = 1.0;
      for (; find.byType(WhoFrontPage).evaluate().isEmpty; took += .1) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await wait(tester, 3);
      return took;
    }

    final first = await show(touch: true);
    expect(first, greaterThan(6), reason: 'the first time everybody sees all of it');
    await p.tap(button('السؤال الجاي'));
    await wait(tester, 1);
    await vote(p);
    expect(await show(touch: true), lessThan(4));
    await p.close();
  });

  testWidgets('whoever wants no animations gets the page at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final p = await atTheBox(tester);
    await p.tap(button('اكشف الفضيحة'));
    await wait(tester, 1);
    expect(find.byType(WhoFrontPage), findsOneWidget);
    await wait(tester, 1);
    expect(button('السؤال الجاي').hitTestable(), findsOneWidget);
    await p.close();
  });

  testWidgets('the page says what the group said: a tie, nobody, and all of them', (tester) async {
    const late = 'مين يقول «أنا بالطريق» وهو لسا بالبيت؟';
    for (final (votes, stamp, headline, question, news) in [
      ({1: 2, 2: 1, 3: 1, 4: 2}, 'تعادل', RegExp(r'^لاعب [12] ولاعب [12]$'), late, 'عرفنا مين يقول «أنا بالطريق» وهو لسا بالبيت!'),
      ({1: 2, 2: 3, 3: 4, 4: 1}, 'عاجل', RegExp(r'^محد اتفق!$'), late, late),
      ({1: 2, 2: 3, 3: 2, 4: 2}, 'بالإجماع', RegExp(r'^لاعب 2$'), 'لو ضاع الريموت، مين أخذه؟', 'لو ضاع الريموت، مين أخذه؟'),
      ({1: 2, 2: 1, 3: 2, 4: 3}, 'عاجل', RegExp(r'^لاعب 2$'), 'أكثر واحد يتأخر على المواعيد؟', 'رسمياً: أكثر واحد يتأخر على المواعيد'),
      ({1: 2, 2: 1, 3: 2, 4: 3}, 'عاجل', RegExp(r'^لاعب 2$'), 'مين يتصل بس يسأل: «أكلتوا؟»', 'عرفنا مين يتصل بس يسأل: «أكلتوا؟»'),
    ]) {
      final p = Party(tester, RoundType.whoAmongUs, players: 4)..game.beginRound();
      final result = GameController.tallyVotes(votes);
      await tester.binding.setSurfaceSize(const Size(400, 800));
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(
              child: WhoFrontPage(question: question, result: result, game: p.state!, last: false, onNext: () {}),
            ),
          ),
        ),
      );
      await wait(tester, 4);
      expect(find.text(stamp), findsOneWidget);
      expect(find.textContaining(headline), findsWidgets);
      expect(find.text(news), findsOneWidget);
      expect(find.text('فاهمين الجماعة'), result.majorityVoters.isEmpty ? findsNothing : findsOneWidget);
      await p.close();
    }
  });

  testWidgets('names are on the page where they can be read, on the smallest phone', (tester) async {
    const short = ['خالد', 'نورة', 'سلمان', 'ريم', 'فهد', 'هيا'];
    for (final votes in <Map<int, int>>[
      {1: 2, 2: 1, 3: 2},
      {1: 2, 2: 3, 3: 2, 4: 2},
      {1: 2, 2: 3, 3: 4, 4: 1},
      {1: 2, 2: 1, 3: 2, 4: 3, 5: 4},
      {1: 2, 2: 1, 3: 2, 4: 3, 5: 2},
      {1: 2, 2: 3, 3: 4, 4: 5, 5: 1},
      {1: 2, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5},
      {1: 2, 2: 1, 3: 2, 4: 2, 5: 2, 6: 2},
    ]) {
      final result = GameController.tallyVotes(votes);
      for (final names in [longNames, short]) {
        final p = Party(tester, RoundType.whoAmongUs, players: votes.length, names: names)..game.beginRound();
        final phone = Phone(tester, size: const Size(360, 640), bars: const EdgeInsets.only(top: 24, bottom: 48));
        await phone.use(
          p.box,
          Material(
            child: WhoFrontPage(question: 'مين فينا؟', result: result, game: p.state!, last: false, onNext: () {}),
          ),
          () async {
            await phone.wait(4);
            await phone.see('$votes');
            if (names == short && result.majorityVoters.length < 4) {
              for (final id in result.majorityVoters) {
                expect(find.text(short[id - 1]), findsOneWidget, reason: 'who gets the points, $votes');
              }
            }
          },
        );
        expect(phone.problems, isEmpty);
      }
    }
  });
}
