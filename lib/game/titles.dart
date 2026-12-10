import 'package:flutter/foundation.dart';

import 'game_controller.dart';
import 'models.dart';

/// A funny title earned from how someone played (GAME_DESIGN.md §6).
@immutable
class AwardedTitle {
  const AwardedTitle({required this.emoji, required this.name, required this.player, required this.reason});
  final String emoji;
  final String name;
  final Player player;

  /// One short line of proof, e.g. "انفضح 5 مرات".
  final String reason;
}

class _Rule {
  const _Rule(this.emoji, this.name, this.value, this.reason, {this.min = 1});
  final String emoji;
  final String name;

  /// Higher is "better" for the title. Null: the player does not qualify.
  final num? Function(PlayerStats s) value;
  final String Function(PlayerStats s) reason;
  final num min;
}

/// Arabic counting: "مرة"، "مرتين"، "3 مرات"، "11 مرة".
String count(int n, String one, String two, String few) => switch (n) {
  1 => one,
  2 => two,
  >= 3 && <= 10 => '$n $few',
  _ => '$n $one',
};

String _times(int n) => count(n, 'مرة', 'مرتين', 'مرات');

/// Titles in priority order: the first ones are the funniest, so they get
/// the first pick of players.
final _rules = <_Rule>[
  _Rule('😂', 'نجم الفضايح', (s) => s.votesReceived, (s) => 'أخذ ${count(s.votesReceived, 'صوت', 'صوتين', 'أصوات')} بالتصويت'),
  _Rule('🎭', 'نجم التمثيل', (s) => s.wordsGuessed, (s) => 'حزّر ${count(s.wordsGuessed, 'كلمة', 'كلمتين', 'كلمات')} على جبينه'),
  _Rule('🧠', 'العقل المدبّر', (s) => s.correct, (s) => '${s.correct} من ${s.answered} صح بالمعلومات'),
  _Rule('🎯', 'فاهم الجماعة', (s) => s.majorityVotes, (s) => 'صوّت مع الأغلبية ${_times(s.majorityVotes)}'),
  _Rule('📜', 'ذاكرة الأولين', (s) => s.proverbsWon, (s) => 'كمّل ${count(s.proverbsWon, 'مثل', 'مثلين', 'أمثال')} قبل الكل'),
  _Rule('⚔️', 'صاحب الثأر', (s) => s.duelsWon, (s) => 'فاز بالمواجهة ${_times(s.duelsWon)}'),
  _Rule('✋', 'أعصاب حديد', (s) => s.fingersWon, (s) => 'فاز بتحدي الأصابع ${_times(s.fingersWon)}'),
  _Rule('💰', 'المراهن الذكي', (s) => s.betsWon, (s) => 'رهانه طلع صح'),
  _Rule('🏃', 'صاحب الأعذار', (s) => s.daresSkipped, (s) => 'قال «أعفيني» ${_times(s.daresSkipped)}'),
  _Rule('🦁', 'قلب الأسد', (s) => s.daresDone, (s) => 'نفّذ حكم العجلة بدون تردد'),
  // Slowest average trivia answer, in seconds; needs two answers to count.
  _Rule(
    '🐢',
    'السلحفاة',
    (s) => s.answered < 2 ? null : s.answerMillis / s.answered / 1000,
    (s) => 'معدّل ${(s.answerMillis / s.answered / 1000).toStringAsFixed(1)} ثانية للجواب',
    min: 4,
  ),
];

/// Gives out up to [max] titles. Each player gets at most one when someone
/// else qualifies too, so the card spreads the fun around the majlis.
List<AwardedTitle> awardTitles(GameState g, {int max = 5}) {
  final taken = <int>{};
  final out = <AwardedTitle>[];
  for (final rule in _rules) {
    if (out.length == max) break;
    final scored = [
      for (final p in g.roster)
        if (rule.value(g.stats[p.id]!) case final v? when v >= rule.min) (p, v),
    ];
    if (scored.isEmpty) continue;
    final best = scored.map((e) => e.$2).reduce((a, b) => a > b ? a : b);
    final top = scored.where((e) => e.$2 == best).map((e) => e.$1).toList();
    // Prefer a player with no title yet; otherwise the best one keeps it.
    final free = top.where((p) => !taken.contains(p.id)).toList();
    final Player pick;
    if (free.isNotEmpty) {
      pick = free.first;
    } else {
      final others = scored.where((e) => !taken.contains(e.$1.id)).toList();
      // Someone else qualifies, but not as well: skip rather than give a
      // second title to the same person or a weak one to someone else.
      if (others.isNotEmpty) continue;
      pick = top.first;
    }
    taken.add(pick.id);
    out.add(AwardedTitle(emoji: rule.emoji, name: rule.name, player: pick, reason: rule.reason(g.stats[pick.id]!)));
  }
  return out;
}

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// "9 ديسمبر 2026": Gulf month names, Western digits like the rest of the app.
String cardDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
