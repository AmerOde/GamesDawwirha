import 'dart:math';

import 'harbouq.dart';

/// What just happened, for حربوق to react to.
enum HarbouqEvent {
  greeting,
  levelStart,
  correct,
  correctFast,
  correctWithHint,
  hardSolved,
  wrong,
  timeUp,
  hint,
  levelPerfect,
  levelPassed,
  levelFailed,
  locked,
}

/// حربوق's lines: smart, sure of himself, teasing but never hurtful.
/// Plain Gulf Arabic. [line] avoids repeating the last line of each kind.
abstract final class HarbouqLines {
  static final _rnd = Random();
  static final _last = <HarbouqEvent, int>{};

  static const Map<HarbouqEvent, List<String>> lines = {
    HarbouqEvent.greeting: [
      'هلا بالذيب! ورّنا شطارتك اليوم',
      'ما يفوتني شي… وأبي أشوف إذا يفوتك أنت',
      'جاهز تشغّل مخك؟ عندي لك ألغاز تدوّخ',
      'أهلين يا محقق! القضايا تنتظرك',
      'العقل زينة… خلنا نشوف زينتك',
    ],
    HarbouqEvent.levelStart: [
      'ركّز معي، التفاصيل الصغيرة هي كل شي',
      'يلا، وعطني عيونك كلها',
      'هالمرحلة فيها لفّة… انتبه',
      'لا تستعجل، المستعجل دايم يطيح',
    ],
    HarbouqEvent.correct: [
      'يا سلام عليك! عينك ما تخطي',
      'كفو، جبتها',
      'صح عليك! قلت لك ركّز وبتلقطها',
      'هذا الكلام! كمّل',
      'ما شاء الله، مخك شغّال',
    ],
    HarbouqEvent.correctFast: ['كفو! جبتها من أول نظرة', 'وش هالسرعة؟ خليت لي شغل؟', 'برق! ما مداني أشرب فنجالي'],
    HarbouqEvent.correctWithHint: ['صح… بس التلميح ساعدك شوي، لا تنكر', 'زين، والمرة الجاية بدون تلميح', 'جبتها بمساعدة حربوق، ما فيها شي'],
    HarbouqEvent.hardSolved: ['أخيراً واحد يفكر مثلي!', 'هذي ما يجيبها إلا الداهية', 'والله إنك حربوق صغير'],
    HarbouqEvent.wrong: [
      'على وين يا بطل؟ ركّز شوي!',
      'قريبة، بس فاتتك شغلة صغيرة',
      'هالمرة سبقتك عجلتك',
      'لا لا… رجّع اقرأها مرة ثانية',
      'حتى أنا غلطت مرة… في عام ١٩٩٠',
    ],
    HarbouqEvent.timeUp: ['خلص الوقت! كنت تفكر ولا نايم؟', 'الوقت ما ينتظر أحد', 'ودّي أعطيك دقيقة زيادة… بس لا'],
    HarbouqEvent.hint: ['خذ هالتلميح وانتبه له زين', 'بعطيك طرف الخيط، والباقي عليك', 'شف هنا… ولا تقول لأحد إني ساعدتك'],
    HarbouqEvent.levelPerfect: ['ثلاث نجوم! ما يفوتك شي… مثلي تماماً', 'مرحلة نظيفة! أنا فخور فيك', 'هذي شغلة محترفين!'],
    HarbouqEvent.levelPassed: ['عديتها! وتقدر تجيب نجوم أكثر', 'زين، بس أعرف إنك تقدر أحسن', 'نجحت، والمرحلة الجاية أصعب شوي'],
    HarbouqEvent.levelFailed: ['ما عليه، حتى المحقق الكبير يخسر جولة', 'رجّع جرّب، هالمرة بتجيبها', 'التسرّع ضيّعك… ركّز وارجع'],
    HarbouqEvent.locked: ['خلّص المرحلة اللي قبلها أول', 'لا تستعجل، كل شي بوقته'],
  };

  /// The face that goes with each event.
  static HarbouqMood mood(HarbouqEvent e) => switch (e) {
    HarbouqEvent.greeting => HarbouqMood.normal,
    HarbouqEvent.levelStart => HarbouqMood.investigate,
    HarbouqEvent.correct || HarbouqEvent.correctWithHint => HarbouqMood.cheer,
    HarbouqEvent.correctFast || HarbouqEvent.levelPerfect => HarbouqMood.win,
    HarbouqEvent.hardSolved => HarbouqMood.laugh,
    HarbouqEvent.wrong || HarbouqEvent.levelFailed => HarbouqMood.lose,
    HarbouqEvent.timeUp => HarbouqMood.shocked,
    HarbouqEvent.hint => HarbouqMood.point,
    HarbouqEvent.levelPassed => HarbouqMood.cheer,
    HarbouqEvent.locked => HarbouqMood.thinking,
  };

  /// A line for [e], never the same one twice in a row.
  static String line(HarbouqEvent e) {
    final list = lines[e]!;
    if (list.length == 1) return list.first;
    var i = _rnd.nextInt(list.length);
    if (i == _last[e]) i = (i + 1) % list.length;
    _last[e] = i;
    return list[i];
  }
}
