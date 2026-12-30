import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/numbers.dart';
import '../engine/ranks.dart';
import '../harbouq_game.dart';
import '../make/mixer.dart';

/// A challenge to a friend, carried whole inside a code the player shares in
/// any chat app: no server keeps it. The friend pastes it, plays the same
/// stop or the same run, and answers with a code of their own.
@immutable
class ChallengeCode {
  const ChallengeCode({
    required this.gameId,
    required this.level,
    required this.score,
    required this.name,
    required this.playerId,
    this.solved,
    this.aids = const {},
    this.replyTo,
    this.answering,
  });

  final String gameId;

  /// Null for one of those there used to be.
  HarbouqGame? get game => HarbouqGame.byId(gameId);

  /// The id of a stop of the road, or of a [Run].
  final String level;
  final int score;

  /// How many were solved, for a run.
  final int? solved;

  /// What the ranks of the sender made easier. It is the same for whoever
  /// answers.
  final Set<Perk> aids;

  /// Who sent it.
  final String name;
  final String playerId;

  /// For an answer: the id of the player who sent the first challenge, and
  /// that player's score which this one answers.
  final String? replyTo;
  final int? answering;

  bool get isReply => replyTo != null;

  /// The seed of the run it is about, or null when it is about a stop.
  int? get seed => game == HarbouqGame.road ? null : Run.seedOf(level);

  /// Whether there is still such a thing to play.
  bool get isPlayable => game == HarbouqGame.road || (seed != null && (game == HarbouqGame.genius || HarbouqGame.puzzles.contains(game)));

  static const prefix = 'HRB-';

  /// Older versions of the game find a level by its place ('l'). This one gets
  /// a place no game has, so they say that they are too old for it.
  String encode() {
    final aid = aids.fold(0, (sum, p) => sum | 1 << p.index);
    final j = {
      'g': gameId,
      'l': oldPlaceOf(level) ?? 999,
      's': score,
      'n': name,
      'p': playerId,
      'r': ?replyTo,
      'o': ?answering,
      if (oldPlaceOf(level) == null) 'i': level,
      'c': ?solved,
      if (aid > 0) 'a': aid,
    };
    return prefix + base64Url.encode(utf8.encode(jsonEncode(j))).replaceAll('=', '');
  }

  /// Finds a code anywhere in [text] (a whole pasted message is fine).
  /// Null when there is none or it is damaged.
  static ChallengeCode? find(String text) {
    final m = RegExp('${RegExp.escape(prefix)}([A-Za-z0-9_-]+)').firstMatch(text);
    if (m == null) return null;
    try {
      final raw = m.group(1)!;
      final padded = raw.padRight((raw.length + 3) ~/ 4 * 4, '=');
      final j = jsonDecode(utf8.decode(base64Url.decode(padded))) as Map<String, dynamic>;
      final name = (j['n'] as String).trim(), aid = j['a'] as int? ?? 0;
      if (name.isEmpty) return null;
      return ChallengeCode(
        gameId: j['g'] as String,
        level: j['i'] as String? ?? levelAt(j['l'] as int),
        score: j['s'] as int,
        solved: j['c'] as int?,
        aids: {
          for (final p in Perk.values)
            if (aid >> p.index & 1 == 1) p,
        },
        name: name.length > NameNumbers.friend ? name.substring(0, NameNumbers.friend) : name,
        playerId: j['p'] as String,
        replyTo: j['r'] as String?,
        answering: j['o'] as int?,
      );
    } catch (_) {
      return null;
    }
  }

  /// The same code always gives the same key, and the one older versions gave
  /// it: used so one code pays once.
  String get key => '$playerId:$gameId:${oldPlaceOf(level) ?? level}:$score:${replyTo ?? ''}';
}

/// The message sent with a challenge. [title] is that of the stop it is about.
String challengeText(ChallengeCode c, {String? title}) {
  final where = title == null ? '«${c.game?.title}»' : 'محطة «$title»', got = '${c.score} نقطة${c.solved == null ? '' : ' وحل ${c.solved}'}';
  final head = c.isReply ? '⚔️ ${c.name} ردّ على تحدّيك في $where: جاب $got!' : '⚔️ ${c.name} يتحدّاك في $where: جاب $got. تقدر تغلبه؟';
  return '$head\nافتح دوّرها ← عالم حربوق ← تحدي الأصدقاء، والصق هالرسالة:\n${c.encode()}';
}
