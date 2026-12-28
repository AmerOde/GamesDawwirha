import '../core/remote.dart';
import '../core/saves.dart';

/// When an ad may show. Pure rules, no SDK, so they can be tested.
///
/// The rules (GAME_DESIGN.md §9): ads never interrupt play.
/// * A سهرة: an interstitial when leaving the winner screen, every second
///   سهرة, never after the very first one.
/// * عالم حربوق: one every third level, never in the first three. The daily
///   challenge and friends' challenges never count.
/// * Never two within ten minutes of each other, and none once ads were removed.
///
/// How often is up to `AdNumbers`, and to [remote] when it says otherwise.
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

  /// Not saved: it has a save of its own.
  Remote remote = const Remote();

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
    if (parties > 1 && parties % remote[Dial.adsEveryParties] == 0) _pending = true;
  }

  /// A عالم حربوق level ended (not the daily, not a friend's challenge).
  void levelFinished() {
    levels++;
    if (levels > remote[Dial.adsFreeLevels] && levels % remote[Dial.adsEveryLevels] == 0) _pending = true;
  }

  /// Whether to show an interstitial now, on the way out of a result screen.
  /// Asking clears the turn either way: a skipped ad is not owed later.
  bool takeTurn(DateTime now) {
    final last = lastShown;
    final due = _pending && !adsRemoved && remote.isOn(Part.ads) && (last == null || now.difference(last).inMinutes >= remote[Dial.adsGapMinutes]);
    _pending = false;
    return due;
  }

  void shown(DateTime now) => lastShown = now;
}

/// Keeps [AdPolicy] across launches.
class AdPolicyStore {
  static Future<SaveSlot<AdPolicy>> _slot() async => SaveSlot(await Saves.open(), Save.ads, parse: AdPolicy.fromJson, toJson: (p) => p.toJson());

  static Future<AdPolicy> load() async {
    try {
      return (await _slot()).read() ?? AdPolicy();
    } catch (_) {
      return AdPolicy();
    }
  }

  static Future<void> save(AdPolicy p) async {
    try {
      await (await _slot()).write(p);
    } catch (_) {
      // Losing a counter only means an ad may come a little sooner or later.
    }
  }
}
