import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/ads/ad_policy.dart';
import 'package:majlis/core/remote.dart';

void main() {
  final t0 = DateTime(2026, 12, 10, 20);

  test('a سهرة: never after the first, then every second one', () {
    final p = AdPolicy();
    final shown = <int>[];
    for (var i = 1; i <= 6; i++) {
      p.partyFinished();
      // Far apart in time, so only the count decides.
      final now = t0.add(Duration(hours: i));
      if (p.takeTurn(now)) {
        shown.add(i);
        p.shown(now);
      }
    }
    expect(shown, [2, 4, 6]);
  });

  test('عالم حربوق: none in the first three levels, then every third', () {
    final p = AdPolicy();
    final shown = <int>[];
    for (var i = 1; i <= 12; i++) {
      p.levelFinished();
      final now = t0.add(Duration(hours: i));
      if (p.takeTurn(now)) {
        shown.add(i);
        p.shown(now);
      }
    }
    expect(shown, [6, 9, 12]);
  });

  test('never two ads within ten minutes, and a skipped turn is not owed', () {
    final p = AdPolicy(parties: 1, lastShown: t0);
    p.partyFinished();
    expect(p.takeTurn(t0.add(const Duration(minutes: 5))), isFalse);
    expect(p.takeTurn(t0.add(const Duration(minutes: 30))), isFalse, reason: 'the turn was used up');
  });

  test('no interstitials once ads were removed', () {
    final p = AdPolicy(parties: 1, adsRemoved: true);
    p.partyFinished();
    expect(p.takeTurn(t0), isFalse);
  });

  test('the console says how often, and whether at all', () {
    List<int> shown(Map<String, String> values) {
      final p = AdPolicy()..remote = Remote.read(values);
      return [
        for (var i = 1; i <= 6; i++)
          if ((p..partyFinished()).takeTurn(t0)) i,
      ];
    }

    expect(shown({}), [2, 4, 6]);
    expect(shown({'ads_every_parties': '3'}), [3, 6]);
    expect(shown({'ads_every_parties': '1'}), [2, 3, 4, 5, 6], reason: 'still never after the very first');
    expect(shown({'ads_on': 'false'}), isEmpty);

    final levels = AdPolicy()..remote = Remote.read({'ads_every_levels': '2', 'ads_free_levels': '5'});
    expect(
      [
        for (var i = 1; i <= 8; i++)
          if ((levels..levelFinished()).takeTurn(t0)) i,
      ],
      [6, 8],
    );

    final gap = AdPolicy(parties: 1, lastShown: t0)
      ..remote = Remote.read({'ads_gap_minutes': '30'})
      ..partyFinished();
    expect(gap.takeTurn(t0.add(const Duration(minutes: 29))), isFalse);
  });

  test('the counts survive a restart', () {
    final p = AdPolicy(parties: 3, levels: 7, lastShown: t0, adsRemoved: true);
    final back = AdPolicy.fromJson(p.toJson());
    expect((back.parties, back.levels, back.lastShown, back.adsRemoved), (3, 7, t0, true));
  });
}
