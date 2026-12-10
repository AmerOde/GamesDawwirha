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
  Achievement('first_clear', '🥇', 'أول خطوة', 'اجتاز أول مرحلة', 1, 20, (p) => p.levelsPassed + p.stat(Stat.cases)),
  Achievement('perfect_1', '⭐', 'كامل', '٣ نجوم في مرحلة', 1, 20, (p) => p.perfectLevels),
  Achievement('no_hints', '🙅', 'بدون مساعدة', 'مرحلة كلها صح بدون تلميح', 1, 30, (p) => p.stat(Stat.cleanLevels)),
  Achievement('streak_10', '🔥', 'ما يغلط', '١٠ أجوبة صح ورا بعض', 10, 50, (p) => p.stat(Stat.bestStreak)),
  Achievement('correct_50', '🧠', 'عقل شغّال', '٥٠ جواب صح', 50, 40, (p) => p.stat(Stat.correct)),
  Achievement('fast_20', '⚡', 'برق', '٢٠ جواب سريع', 20, 40, (p) => p.stat(Stat.fast)),
  Achievement('cases_5', '🕵️', 'محقق القضايا', 'حل ٥ قضايا', 5, 50, (p) => p.stat(Stat.cases)),
  Achievement('liar_9', '🤥', 'كاشف الكذّابين', '٩ نجوم في مين الكذّاب', 9, 50, (p) => p.starsIn(HarbouqGame.liar)),
  Achievement('all_games', '🗺️', 'جوّال', 'العب الألعاب الثمانية', 8, 60, (p) => p.gamesPlayed),
  Achievement('daily_3', '☀️', 'على الموعد', 'تحدي اليوم ٣ أيام ورا بعض', 3, 30, (p) => p.stat(Stat.bestDaily)),
  Achievement('friend_win', '⚔️', 'غلبت صاحبك', 'اربح تحدي صديق', 1, 30, (p) => p.stat(Stat.duelWins)),
  Achievement('perfect_10', '🌟', 'نجم النجوم', '٣ نجوم في ١٠ مراحل', 10, 80, (p) => p.perfectLevels),
  Achievement('genius_clean', '👑', 'داهية حقيقي', 'مرحلة من تحدي الداهية بدون ما تخسر قلب', 1, 80, (p) => p.stat(Stat.geniusClean)),
  Achievement('streak_25', '🌋', 'ولّعت', '٢٥ جواب صح ورا بعض', 25, 100, (p) => p.stat(Stat.bestStreak)),
  Achievement('daily_7', '🌙', 'أسبوع كامل', 'تحدي اليوم ٧ أيام ورا بعض', 7, 70, (p) => p.stat(Stat.bestDaily)),
  Achievement('friends_5', '🤝', 'الشلّة', 'تحدّى ٥ أصحاب', 5, 40, (p) => p.friends.length),
  Achievement('correct_200', '⚙️', 'ماكينة ألغاز', '٢٠٠ جواب صح', 200, 100, (p) => p.stat(Stat.correct)),
  Achievement('level_5', '🎖️', 'صاعد', 'وصّل المستوى ٥', 5, 0, (p) => p.playerLevel),
  Achievement('level_10', '🏆', 'كبير المحققين', 'وصّل المستوى ١٠', 10, 0, (p) => p.playerLevel),
];
