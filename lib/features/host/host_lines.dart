import 'dart:math';

/// سلّوم's lines, in white Gulf dialect.
///
/// GAME_DESIGN.md §5 asks for 20+ per situation in the full game; the
/// prototype carries a starter set. Picks avoid repeating the last line.
abstract final class HostLines {
  static final _rnd = Random();
  static final _last = <List<String>, String>{};

  static String pick(List<String> lines, [String name = '']) {
    var line = lines[_rnd.nextInt(lines.length)];
    if (lines.length > 1) {
      while (line == _last[lines]) {
        line = lines[_rnd.nextInt(lines.length)];
      }
    }
    _last[lines] = line;
    return line.replaceAll('{name}', name);
  }

  static const greeting = [
    'هلا والله بالربع! جهّزوا القهوة، السهرة بتولّع 🔥',
    'حيّ الله الجمعة! مين اللي جاي يخسر الليلة؟',
    'أنا سلّوم، وهذي سهرتكم… لا تفشّلوني!',
    'يا هلا! ترا اللي يخسر يسوّي الشاي ☕',
    'الجوال بيدور، والفضايح بتطلع… يلا!',
    'نوّرتوا المجلس! خلّوا الجوالات الثانية على جنب 😏',
  ];

  static const passPhone = [
    'لا أحد يطل على الشاشة! 👀',
    'عطوه الجوال… وأنتم ارجعوا لورا شوي',
    'ركّز يا {name}، الكل يناظرك',
    'دورك يا {name}! لا تفشّلنا',
  ];

  static const tapToFlip = ['اقلب الكرت… إذا قلبك قوي 😅', 'جاهز؟ الوقت يبدأ أول ما تقلبه'];

  static const correct = [
    'كفو! هذا الذكاء ولا بلاش 👏',
    'صح! والله إنك فاهم',
    'يا سلام! طلعت مب سهل',
    'إجابة أحلى من كبسة يوم الجمعة 😋',
    'شفتوا؟ هذا اللي نبيه!',
  ];

  static const wrong = [
    'لا لا لا… هذي أغلط من كبسة بلا ملح 😅',
    'يا حليلك… قريب بس مب هي',
    'خلاص، نعتبرها ما صارت 🙈',
    'وش هذا؟! ضحّكتني والله',
    'لا تزعل، الحياة فيها فرص ثانية… بس مب الحين',
  ];

  static const timeUp = ['خلص الوقت! كنت تفكر ولا نايم؟ 😴', 'الساعة ما تنتظر أحد يا الحبيب', 'نمت؟ والله إنك نمت!'];

  static const drumroll = ['لحظة لحظة… الطبول! 🥁', 'الفايز الليلة هو…'];

  static const winner = [
    'مبروك يا {name}! الليلة ليلتك 👑',
    '{name} كسّر الدنيا! والباقين… الله يعوّضكم',
    'صفّقوا لـ{name}! والخسرانين يسوّون الشاي ☕',
  ];
}
