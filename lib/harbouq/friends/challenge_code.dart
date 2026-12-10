import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../harbouq_game.dart';

/// A challenge to a friend, carried whole inside a code the player shares in
/// any chat app: no server keeps it. The friend pastes it, plays the same
/// level, and answers with a code of their own.
@immutable
class ChallengeCode {
  const ChallengeCode({
    required this.game,
    required this.level,
    required this.score,
    required this.name,
    required this.playerId,
    this.replyTo,
    this.answering,
  });

  final HarbouqGame game;
  final int level;
  final int score;

  /// Who sent it.
  final String name;
  final String playerId;

  /// For an answer: the id of the player who sent the first challenge, and
  /// that player's score which this one answers.
  final String? replyTo;
  final int? answering;

  bool get isReply => replyTo != null;

  static const prefix = 'HRB-';

  String encode() {
    final j = {'g': game.id, 'l': level, 's': score, 'n': name, 'p': playerId, 'r': ?replyTo, 'o': ?answering};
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
      final game = HarbouqGame.byId(j['g'] as String);
      if (game == null || game == HarbouqGame.mystery) return null;
      final name = (j['n'] as String).trim();
      if (name.isEmpty) return null;
      return ChallengeCode(
        game: game,
        level: j['l'] as int,
        score: j['s'] as int,
        name: name.length > 20 ? name.substring(0, 20) : name,
        playerId: j['p'] as String,
        replyTo: j['r'] as String?,
        answering: j['o'] as int?,
      );
    } catch (_) {
      return null;
    }
  }

  /// The same code always gives the same key: used so one code pays once.
  String get key => '$playerId:${game.id}:$level:$score:${replyTo ?? ''}';
}

/// The message sent with a challenge.
String challengeText(ChallengeCode c) {
  final head = c.isReply
      ? '⚔️ ${c.name} ردّ على تحدّيك في «${c.game.title}» – المرحلة ${c.level + 1}: جاب ${c.score} نقطة!'
      : '⚔️ ${c.name} يتحدّاك في «${c.game.title}» – المرحلة ${c.level + 1}: جاب ${c.score} نقطة. تقدر تغلبه؟';
  return '$head\nافتح دوّرها ← عالم حربوق ← تحدي الأصدقاء، والصق هالرسالة:\n${c.encode()}';
}
