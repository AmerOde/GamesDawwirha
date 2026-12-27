import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/numbers.dart';

/// When an ad may show. Pure rules, no SDK, so they can be tested.
///
/// The rules (GAME_DESIGN.md §9): ads never interrupt play.
/// * A سهرة: an interstitial when leaving the winner screen, every second
///   سهرة, never after the very first one.
/// * عالم حربوق: one every third level, never in the first three. The daily
///   challenge and friends' challenges never count.
/// * Never two within [AdNumbers.gap] of each other, and none once ads were removed.
class AdPolicy {
  AdPolicy({this.parties = 0, this.levels = 0, this.lastShown, this.adsRemoved = false});

  factory AdPolicy.fromJson(Map<String, dynamic> j) => AdPolicy(
    parties: j['parties'] as int? ?? 0,
    levels: j['levels'] as int? ?? 0,
    lastShown: j['last'] == null ? null : DateTime.fromMillisecondsSinceEpoch(j['last'] as int),
    adsRemoved: j['removed'] as bool? ?? false,
  );

  /// سهرات finished on this phone.
  int parties;

  /// عالم حربوق levels finished (plain ones only).
  int levels;
  DateTime? lastShown;

  /// Bought «بدون إعلانات»: no interstitials. Rewarded ads stay, by choice.
  bool adsRemoved;

  bool _pending = false;

  Map<String, dynamic> toJson() => {
    'parties': parties,
    'levels': levels,
    if (lastShown != null) 'last': lastShown!.millisecondsSinceEpoch,
    if (adsRemoved) 'removed': true,
  };

  /// A سهرة ended.
  void partyFinished() {
    parties++;
    if (parties % AdNumbers.everyParties == 0) _pending = true;
  }

  /// A عالم حربوق level ended (not the daily, not a friend's challenge).
  void levelFinished() {
    levels++;
    if (levels > AdNumbers.freeLevels && levels % AdNumbers.everyLevels == 0) _pending = true;
  }

  /// Whether to show an interstitial now, on the way out of a result screen.
  /// Asking clears the turn either way: a skipped ad is not owed later.
  bool takeTurn(DateTime now) {
    final due = _pending && !adsRemoved && (lastShown == null || now.difference(lastShown!) >= AdNumbers.gap);
    _pending = false;
    return due;
  }

  void shown(DateTime now) => lastShown = now;
}

/// Keeps [AdPolicy] across launches.
class AdPolicyStore {
  static const _key = 'ads_v1';

  static Future<AdPolicy> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      return raw == null ? AdPolicy() : AdPolicy.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return AdPolicy();
    }
  }

  static Future<void> save(AdPolicy p) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(p.toJson()));
    } catch (_) {
      // Losing a counter only means an ad may come a little sooner or later.
    }
  }
}
