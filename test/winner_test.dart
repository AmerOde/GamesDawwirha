import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/game/winner_stage.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/falling_crown.dart';
import 'package:majlis/widgets/game_icon_button.dart';

import 'fonts.dart';
import 'party_helpers.dart';

/// The end of a سهرة in which «لاعب 1» has the first of these [points], and so on.
class _TheEnd extends Party {
  _TheEnd(WidgetTester tester, List<int> points, {bool teams = false, super.names})
    : super(
        tester,
        RoundType.proverb,
        players: points.length,
        teams: {
          if (teams)
            for (var i = 1; i <= points.length; i++) i: Team.values[(i - 1) % 2],
        },
      ) {
    box.read(gameProvider.notifier).state = state!.copyWith(
      phase: GamePhase.finished,
      stats: {for (final (i, p) in points.indexed) i + 1: PlayerStats(score: p)},
    );
  }

  var _now = 0;

  /// Plays on up to [ms] after the beginning.
  Future<void> until(int ms) async {
    while (_now < ms) {
      _now += 20;
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Which of the players can be seen by name.
  Set<int> get shown => {
    for (final p in state!.roster)
      if (find.text(p.name).evaluate().isNotEmpty) p.id,
  };

  BigButton button(String label) => tester.widget(find.byWidgetPredicate((w) => w is BigButton && w.label == label));
}

void main() {
  setUpAll(loadAppFonts);

  test('from the lowest place up, then the drum, then the winner. Whoever shares a place comes up together', () {
    for (final (ranks, lower) in [
      ([1, 2, 3], [3, 2]),
      ([1, 1, 3], [3]),
      ([1, 2, 2], [2]),
      ([1, 1, 1], <int>[]),
      (<int>[], <int>[]),
    ]) {
      final plan = WinnerPlan(ranks);
      expect(plan.lower, lower);
      final times = [WinnerPlan.rise, for (final r in lower) plan.up(r), plan.roll, plan.reveal, plan.crowned, plan.all];
      for (var i = 1; i < times.length; i++) {
        expect(times[i], greaterThan(times[i - 1]), reason: '$ranks: $times');
      }
      expect(plan.reveal, lessThan(4000), reason: 'nobody likes to wait long for a name');
    }
  });

  testWidgets('nobody sees who won before the drum has rolled, and there is nothing to press until then', (tester) async {
    final e = _TheEnd(tester, [320, 280, 150, 90, 60]), felt = feel(tester), plan = WinnerPlan(const [1, 2, 3]);
    await e.begin();
    await e.until(400);
    expect(e.shown, isEmpty);
    expect(find.text('المركز الثالث'), findsOneWidget);
    await e.until(plan.up(3) + 60);
    expect(e.shown, {3});
    await e.until(plan.up(2) + 60);
    expect(e.shown, {3, 2});
    await e.until(plan.reveal - 400);
    expect(e.shown, {3, 2});
    expect(find.text('والفايز هو...'), findsOneWidget);
    expect(
      [e.button('سهرة ثانية').onPressed, e.button('شارك').onPressed, tester.widget<GameIconButton>(find.byType(GameIconButton)).onPressed],
      [null, null, null],
    );

    await e.until(plan.reveal + 60);
    expect(find.text('فايز السهرة'), findsOneWidget);
    expect(e.shown, contains(1));
    await e.until(plan.all + 1500);
    expect(e.shown, {1, 2, 3, 4, 5}, reason: 'the rest of the table is under the podium');
    for (final b in ['سهرة ثانية', 'شارك']) {
      expect(find.text(b).hitTestable(), findsOneWidget);
      expect(e.button(b).onPressed, isNotNull);
    }
    expect([for (final (_, how) in felt) how], ['mediumImpact', 'mediumImpact', 'heavyImpact', 'mediumImpact']);
    for (final (i, at) in [plan.up(3), plan.up(2), plan.reveal, plan.crowned].indexed) {
      expect(felt[i].$1, closeTo(at, 45));
    }
    await e.close();
  });

  testWidgets('whoever wants no animations has all of it at once, and feels only the win', (tester) async {
    noAnimations(tester);
    for (final points in [
      [320, 280, 150, 90],
      [200, 200],
    ]) {
      final e = _TheEnd(tester, points), felt = feel(tester);
      await e.begin();
      await e.until(100);
      expect(e.button('سهرة ثانية').onPressed, isNotNull);
      expect(find.text(points.length > 2 ? 'فايز السهرة' : 'تعادل!'), findsOneWidget);
      await e.until(2500);
      expect(e.shown.length, points.length);
      expect(felt.length, 1);
      await e.close();
    }
  });

  testWidgets('everyone who shares the first place gets a crown and a pedestal of gold', (tester) async {
    for (final (points, title, crowns) in [
      ([200, 200, 90, 90], 'تعادل!', 2),
      ([200, 200, 200, 90], 'تعادل!', 3),
      ([300, 200, 200], 'فايز السهرة', 1),
    ]) {
      final e = _TheEnd(tester, points);
      await e.begin();
      await e.until(8000);
      expect(find.text(title), findsOneWidget);
      expect(find.byType(FallingCrown), findsNWidgets(crowns));
      expect(e.shown.length, points.length);
      await e.close();
    }
  });

  testWidgets('without a podium: two who play, a team, one alone, and a night of zeros', (tester) async {
    for (final (points, teams, title, name, crowns) in [
      ([200, 90], false, 'فايز السهرة', 'لاعب 1', 1),
      ([200, 200], false, 'تعادل!', 'لاعب 1 ولاعب 2', 2),
      ([80, 200, 90, 40], true, 'فايز السهرة', 'فريق الشاي', 2),
      ([120], false, 'نتيجتك', 'لاعب 1', 1),
      ([0, 0, 0], false, 'ما أحد فاز!', 'صفر للكل', 0),
      ([0, 0], false, 'ما أحد فاز!', 'صفر للكل', 0),
    ]) {
      final e = _TheEnd(tester, points, teams: teams);
      await e.begin();
      await e.until(500);
      expect(find.byType(WinnerStand), findsOneWidget, reason: '$points');
      // Only the plate that is hammered on in the end is hidden so far: the
      // table under it is not there at all.
      expect(find.byType(FallingCrown), findsNothing);
      await e.until(7000);
      expect(find.text(title), findsOneWidget, reason: '$points');
      expect(find.text(name), findsWidgets);
      expect(find.byType(FallingCrown), findsNWidgets(crowns));
      await e.close();
    }
  });

  testWidgets('on the podium no name lies under another one, however long they are', (tester) async {
    for (final points in [
      [300, 200, 100],
      [300, 300, 100],
      [300, 300, 300],
      [300, 200, 200],
    ]) {
      const long = ['عبدالرحمن الشمري', 'فاطمة الزهراني', 'محمد القحطاني'];
      final e = _TheEnd(tester, points, names: long);
      await e.begin();
      await e.until(8000);
      final rects = [for (final n in long) tester.getRect(find.text(n))]..sort((a, b) => a.left.compareTo(b.left));
      expect(rects.first.left, greaterThanOrEqualTo(0));
      expect(rects.last.right, lessThanOrEqualTo(400));
      for (var i = 1; i < 3; i++) {
        expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right - 1), reason: '$points: $rects');
      }
      await e.close();
    }
  });
}
