import 'package:flutter/foundation.dart';

import '../harbouq_game.dart';
import 'progress.dart';

/// حربوق's names for the player, by level: the first entry whose level is
/// reached, from the top.
const titles = [
  (level: 18, title: 'حربوق الصغير'),
  (level: 14, title: 'داهية'),
  (level: 10, title: 'محقق خبير'),
  (level: 7, title: 'محقق'),
  (level: 5, title: 'ملاحظ'),
  (level: 3, title: 'فضولي'),
  (level: 1, title: 'مبتدئ'),
];

String titleFor(int level) => titles.firstWhere((t) => level >= t.level).title;

/// The next title and the level it comes at, or null at the top.
({int level, String title})? nextTitle(int level) {
  ({int level, String title})? next;
  for (final t in titles) {
    if (t.level > level) next = t;
  }
  return next;
}

/// Something to aim for. [value] reads how far the player is; it is met at
/// [goal]. Its [xp] is paid once, when unlocked.
@immutable
class Achievement {
  const Achievement(this.id, this.emoji, this.title, this.goalText, this.goal, this.xp, this.value);
  final String id;
  final String emoji;
  final String title;
  final String goalText;
  final int goal;
  final int xp;
  final int Function(HarbouqProgress p) value;

  bool isMet(HarbouqProgress p) => value(p) >= goal;

  /// 0–1, for a progress bar.
  double progress(HarbouqProgress p) => (value(p) / goal).clamp(0, 1).toDouble();
}

/// All of them, easiest first. Level achievements pay no XP: their XP could
/// only ever come from the level they reward.
final achievements = <Achievement>[
  Achievement('first_clear', '🥇', 'أول خطوة', 'اجتاز أول محطة', 1, 20, (p) => p.levelsPassed + p.stat(Stat.cases)),
  Achievement('perfect_1', '⭐', 'كامل', '3 نجوم في محطة', 1, 20, (p) => p.perfectLevels),
  Achievement('no_hints', '🔍', 'بدون مساعدة', 'محطة كلها صح بدون ولا عدسة', 1, 30, (p) => p.stat(Stat.cleanLevels)),
  Achievement('treasure_1', '🫖', 'أول كنز', 'رجّع كنز الفصل الأول', 1, 40, (p) => p.stat(Stat.treasures)),
  Achievement('streak_10', '🔥', 'ما يغلط', '10 أجوبة صح ورا بعض', 10, 50, (p) => p.stat(Stat.bestStreak)),
  Achievement('correct_50', '🧠', 'عقل شغّال', '50 جواب صح', 50, 40, (p) => p.stat(Stat.correct)),
  Achievement('fast_20', '⚡', 'برق', '20 جواب سريع', 20, 40, (p) => p.stat(Stat.fast)),
  Achievement('cases_5', '🕵️', 'محقق القضايا', 'حل 5 قضايا', 5, 50, (p) => p.stat(Stat.cases)),
  Achievement('six_games', '🎒', 'جوّال', 'حل لغز من كل لعبة من الست', 6, 60, (p) => p.gamesPlayed),
  Achievement('safes_12', '🗝️', 'فتّاح خزن', 'افتح 12 خزنة', 12, 50, (p) => p.solvedIn(HarbouqGame.safe)),
  Achievement('liars_12', '🎩', 'كاشف الكذّابين', 'اكشف 12 كذّاب', 12, 50, (p) => p.solvedIn(HarbouqGame.liar)),
  Achievement('ciphers_12', '✉️', 'كاسر الشفرات', 'فك 12 رسالة', 12, 50, (p) => p.solvedIn(HarbouqGame.cipher)),
  Achievement('witness_12', '📷', 'ذاكرة كاميرا', 'اشهد على 12 مكان', 12, 50, (p) => p.solvedIn(HarbouqGame.witness)),
  Achievement('daily_3', '☀️', 'على الموعد', 'تحدي اليوم 3 أيام ورا بعض', 3, 30, (p) => p.stat(Stat.bestDaily)),
  Achievement('friend_win', '⚔️', 'غلبت صاحبك', 'اربح تحدي صديق', 1, 30, (p) => p.stat(Stat.duelWins)),
  Achievement('perfect_10', '🌟', 'نجم النجوم', '3 نجوم في 10 محطات', 10, 80, (p) => p.perfectLevels),
  Achievement('run_10', '👑', 'داهية حقيقي', 'حل 10 ألغاز بجولة وحدة من تحدي الداهية', 10, 80, (p) => p.runOf(HarbouqGame.genius).most),
  Achievement('treasure_3', '🦅', 'نص الطريق', 'رجّع 3 كنوز للحارة', 3, 80, (p) => p.stat(Stat.treasures)),
  Achievement('streak_25', '🌋', 'ولّعت', '25 جواب صح ورا بعض', 25, 100, (p) => p.stat(Stat.bestStreak)),
  Achievement('daily_7', '🌙', 'أسبوع كامل', 'تحدي اليوم 7 أيام ورا بعض', 7, 70, (p) => p.stat(Stat.bestDaily)),
  Achievement('friends_5', '🤝', 'الشلّة', 'تحدّى 5 أصحاب', 5, 40, (p) => p.friends.length),
  Achievement('correct_200', '📚', 'ماكينة ألغاز', '200 جواب صح', 200, 100, (p) => p.stat(Stat.correct)),
  Achievement('treasure_6', '🎁', 'رجّعت كل الكنوز', 'كمّل الرحلة لآخرها', 6, 150, (p) => p.stat(Stat.treasures)),
  Achievement('run_20', '🧠', 'مخ حربوق', 'حل 20 لغز بجولة وحدة من تحدي الداهية', 20, 150, (p) => p.runOf(HarbouqGame.genius).most),
  Achievement('level_5', '🎖️', 'صاعد', 'وصّل المستوى 5', 5, 0, (p) => p.playerLevel),
  Achievement('level_10', '🏆', 'كبير المحققين', 'وصّل المستوى 10', 10, 0, (p) => p.playerLevel),
];
