import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/ads/ad_policy.dart';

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

  test('the counts survive a restart', () {
    final p = AdPolicy(parties: 3, levels: 7, lastShown: t0, adsRemoved: true);
    final back = AdPolicy.fromJson(p.toJson());
    expect((back.parties, back.levels, back.lastShown, back.adsRemoved), (3, 7, t0, true));
  });
}
