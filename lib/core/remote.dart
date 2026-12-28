/// What can be changed without an update of the app: the switches, numbers and
/// notices of Firebase Remote Config. tool/remote_config.json has all of them,
/// with what each one does, and docs/remote-guide.md says how to use them.
///
/// Every value is checked by itself. One that is missing, misspelled or out of
/// its range counts as not there, so a [Remote] with nothing in it is the game
/// as it was built.
library;

import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'numbers.dart';
import 'telemetry.dart';
import 'version.dart';

/// Something with a true/false of its own that can switch it off from afar:
/// the rounds (`RoundType`), the games of عالم حربوق (`HarbouqGame`) and every
/// [Part].
abstract interface class Switchable {
  /// The name of its switch. It never changes: versions out there ask for it.
  String get switchName;
}

/// The parts of the app that are neither a round nor a game.
enum Part implements Switchable {
  /// Rooms with friends far away.
  online('play_online'),

  /// لغز اليوم
  daily('play_daily'),

  /// All of عالم حربوق, and its تحدي اليوم alone.
  harbouq('play_harbouq'),
  harbouqDaily('play_harbouq_daily'),

  /// ⚔️ الثأر and 💰 the bets, between the rounds of a سهرة.
  duels('round_duel'),
  bets('round_bet'),

  /// All ads, and only the ones a player asks for.
  ads('ads_on'),
  rewardedAds('ads_rewarded_on');

  const Part(this.switchName);

  @override
  final String switchName;
}

/// The numbers of core/numbers.dart that can be turned from afar, and how far.
/// Those that a text says in words are not here.
enum Dial {
  shortRounds('rounds_short', PartyNumbers.shortRounds, least: 3, most: 10),
  normalRounds('rounds_normal', PartyNumbers.normalRounds, least: 3, most: 10),
  longRounds('rounds_long', PartyNumbers.longRounds, least: 3, most: 10),
  triviaSeconds('trivia_seconds', PartyNumbers.triviaSeconds, least: 10, most: 30),

  xpPerCorrect('xp_per_correct', HarbouqNumbers.xpPerCorrect, most: 10),
  xpCorrectCap('xp_correct_cap', HarbouqNumbers.xpCorrectCap, most: 100),
  xpPerNewStar('xp_new_star', HarbouqNumbers.xpPerNewStar, most: 100),
  xpFirstClear('xp_first_clear', HarbouqNumbers.xpFirstClear, most: 200),
  xpDaily('xp_daily', HarbouqNumbers.xpDaily, most: 200),
  xpDailyStreak('xp_daily_streak', HarbouqNumbers.xpDailyStreak, most: 50),
  xpDuel('xp_duel', HarbouqNumbers.xpDuel, most: 100),
  xpDuelWin('xp_duel_win', HarbouqNumbers.xpDuelWin, most: 100),

  adsGapMinutes('ads_gap_minutes', AdNumbers.gapMinutes, least: 3, most: 1440),
  adsEveryParties('ads_every_parties', AdNumbers.everyParties, least: 1, most: 50),
  adsEveryLevels('ads_every_levels', AdNumbers.everyLevels, least: 1, most: 50),
  adsFreeLevels('ads_free_levels', AdNumbers.freeLevels, most: 100);

  const Dial(this.key, this.usual, {this.least = 0, required this.most});

  final String key;

  /// What it is until the console says something else.
  final int usual;
  final int least;
  final int most;
}

/// The names of everything that is neither a switch nor a [Dial].
abstract final class RemoteKeys {
  static const release = 'content_release';
  static const maintenance = 'maintenance';
  static const minVersion = 'min_version';
  static const updateLink = 'update_link';
  static const packsOff = 'packs_off';
  static const featuredPack = 'featured_pack';
  static const event = 'event';
  static const country = 'country';

  static const all = [release, maintenance, minVersion, updateLink, packsOff, featuredPack, event, country];
}

/// A special time: Ramadan, a final, a weekend of double XP.
@immutable
class RemoteEvent {
  const RemoteEvent({required this.title, required this.emoji, required this.line, required this.from, required this.to, this.pack, this.xpTimes = 1});

  factory RemoteEvent._read(Map<String, dynamic> j) {
    final xpTimes = j['xp'] ?? 1;
    if (xpTimes is! int || xpTimes < 1 || xpTimes > 3) throw FormatException('xp $xpTimes');
    final event = RemoteEvent(
      title: _text(j, 'title'),
      emoji: _text(j, 'emoji'),
      line: _text(j, 'line'),
      from: momentOf(j['from']),
      to: momentOf(j['to']),
      pack: j['pack'] as String?,
      xpTimes: xpTimes,
    );
    if (!event.to.isAfter(event.from)) throw const FormatException('to is before from');
    return event;
  }

  final String title;
  final String emoji;
  final String line;
  final DateTime from;
  final DateTime to;

  /// The pack it opens the setup screen with.
  final String? pack;

  /// How many times the usual XP عالم حربوق pays meanwhile.
  final int xpTimes;
}

/// The game is closed for a while. It opens again by itself, also on a phone
/// that hears nothing more from us.
@immutable
class Maintenance {
  const Maintenance({required this.line, required this.from, required this.to});

  factory Maintenance._read(Map<String, dynamic> j) {
    final closed = Maintenance(line: _text(j, 'line'), from: momentOf(j['from']), to: momentOf(j['to']));
    if (!closed.to.isAfter(closed.from)) throw const FormatException('to is before from');
    if (closed.to.difference(closed.from) > longest) throw const FormatException('closed for too long');
    return closed;
  }

  /// What سلّوم says about it.
  final String line;
  final DateTime from;
  final DateTime to;

  /// A mistake in the year must not close the game for that long.
  static const longest = Duration(days: 3);
}

@immutable
class Remote {
  /// The game as it was built.
  const Remote() : this._(const {}, const {}, 0, const {}, null, null, null, null, null, null);

  const Remote._(
    this._off,
    this._dials,
    this.release,
    this.packsOff,
    this.featuredPack,
    this.country,
    this._minVersion,
    this.updateLink,
    this._event,
    this._maintenance,
  );

  /// Reads [values] as the console has them: every one of them is a text.
  factory Remote.read(Map<String, String> values) {
    T? read<T>(String key, T? Function(String) parse) {
      final text = values[key]?.trim() ?? '';
      if (text.isEmpty || text == '{}') return null;
      try {
        return parse(text);
      } catch (e, st) {
        Telemetry.error(e, st, where: 'remote $key');
        return null;
      }
    }

    int inRange(String key, String text, int least, int most) {
      final n = int.parse(text);
      return n >= least && n <= most ? n : throw FormatException('$key is $n: not from $least to $most');
    }

    Map<String, dynamic> object(String text) => jsonDecode(text) as Map<String, dynamic>;

    return Remote._(
      {
        for (final MapEntry(:key, :value) in values.entries)
          if (value.trim().toLowerCase() == 'false') key,
      },
      {for (final d in Dial.values) d: ?read(d.key, (t) => inRange(d.key, t, d.least, d.most))},
      read(RemoteKeys.release, (t) => inRange(RemoteKeys.release, t, 0, 1000000)) ?? 0,
      read(RemoteKeys.packsOff, (t) => {...t.split(RegExp(r'[\s,،]+'))}..remove('')) ?? const {},
      read(RemoteKeys.featuredPack, (t) => t),
      read(RemoteKeys.country, (t) => t.toUpperCase()),
      read(RemoteKeys.minVersion, (t) {
        olderThan(t);
        return t;
      }),
      read(RemoteKeys.updateLink, (t) {
        final link = Uri.parse(t);
        return link.isScheme('https') ? link : throw FormatException('not a https link', t);
      }),
      read(RemoteKeys.event, (t) => RemoteEvent._read(object(t))),
      read(RemoteKeys.maintenance, (t) => Maintenance._read(object(t))),
    );
  }

  final Set<String> _off;
  final Map<Dial, int> _dials;

  /// The content the game plays with: 0 for the app's own, or the number of a
  /// release (content/release/).
  final int release;

  /// Packs taken away in a hurry, without a new release.
  final Set<String> packsOff;

  /// The pack to put forward.
  final String? featuredPack;

  /// Where the phone is («SA»), as Google sees it from its connection. Null
  /// when nobody said.
  final String? country;

  final String? _minVersion;

  /// Where to get the new version, if not the store's own page.
  final Uri? updateLink;

  final RemoteEvent? _event;
  final Maintenance? _maintenance;

  bool isOn(Switchable s) => !_off.contains(s.switchName);

  int operator [](Dial dial) => _dials[dial] ?? dial.usual;

  /// Whether this version of the app is too old to go on with.
  bool get tooOld => _minVersion != null && olderThan(_minVersion);

  /// The event that is on right now.
  RemoteEvent? get event => switch (_event) {
    final e? when isNowIn(e.from, e.to) => e,
    _ => null,
  };

  int get xpTimes => event?.xpTimes ?? 1;

  /// Why the game is closed right now, if it is.
  Maintenance? get maintenance => switch (_maintenance) {
    final m? when isNowIn(m.from, m.to) => m,
    _ => null,
  };

  /// When [event] or [maintenance] is next going to be something else, all by
  /// itself.
  DateTime? get nextChange {
    final now = clock.now();
    final ahead = [
      for (final at in [_event?.from, _event?.to, _maintenance?.from, _maintenance?.to])
        if (at != null && at.isAfter(now)) at,
    ];
    return ahead.isEmpty ? null : ahead.reduce((a, b) => a.isBefore(b) ? a : b);
  }
}

/// Whether it is [from] or later, and not [to] yet. Without one of them that
/// side is open.
bool isNowIn(DateTime? from, DateTime? to) {
  final now = clock.now();
  return (from == null || !now.isBefore(from)) && (to == null || now.isBefore(to));
}

/// A moment written with its offset, «2027-02-08T00:00:00+03:00», so that it is
/// the same moment on every phone.
DateTime momentOf(Object? text) {
  final at = DateTime.parse(text as String);
  if (!at.isUtc) throw FormatException('الوقت بدون فرق التوقيت (+03:00)', text);
  return at;
}

String _text(Map<String, dynamic> j, String key) => switch (j[key]) {
  final String text when text.trim().isNotEmpty => text,
  _ => throw FormatException('no $key'),
};
