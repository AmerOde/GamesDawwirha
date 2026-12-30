import 'package:flutter/material.dart';

import '../core/remote.dart';
import '../core/theme.dart';

/// The brain games of عالم حربوق, and what is made of them.
enum HarbouqGame implements Switchable {
  /// The journey through the chapters, with challenges of all the games.
  road(
    id: 'road',
    title: 'ورا الملثّم',
    tagline: 'رجّع كنوز الحارة',
    art: 'game_road',
    emoji: '🗺️',
    color: Color(0xFF7A45D8),
    rules: ['كل محطة فيها ألغاز تقرّبك من الملثّم', 'نجمة وحدة تفتح لك المحطة اللي بعدها', 'رجّع كنز كل فصل، واعرف مين ورا اللثام'],
  ),
  eagleEye(
    id: 'eagle_eye',
    title: 'عين الصقر',
    tagline: 'فيه شي تغيّر بالمكان',
    art: 'game_eagle_eye',
    emoji: '🦅',
    color: Color(0xFF4F8CFF),
    rules: ['الصورة الأولى قبل، والثانية بعد', 'اضغط على كل شي تغيّر بالصورة الثانية', 'الضغط العشوائي محسوب عليك'],
  ),
  witness(
    id: 'witness',
    title: 'شاهد عيان',
    tagline: 'شفت كل شي؟ أثبت!',
    art: 'game_witness',
    emoji: '👁️',
    color: AppColors.turquoise,
    rules: ['احفظ المكان قبل لا تطفي الأنوار', 'بعدها حربوق يسألك عن اللي شفته', 'غلطة وحدة مسموحة'],
  ),
  liar(
    id: 'liar',
    title: 'مين الكذّاب؟',
    tagline: 'كل واحد يحلف إنه صادق',
    art: 'game_who_is_lying',
    emoji: '🤥',
    color: AppColors.coral,
    rules: ['اقرأ القصة وكلام كل واحد', 'واحد بس يكذب، وكلامه ما يركب', 'اختره واتّهمه'],
  ),
  safe(
    id: 'safe',
    title: 'افتح الخزنة',
    tagline: 'محاولاته الفاشلة تكشف الرقم',
    art: 'game_safe',
    emoji: '🔐',
    color: AppColors.gold,
    rules: ['كل محاولة للملثّم معها جواب الخزنة', 'الأخضر رقم بمكانه، والأصفر رقم صح بغير مكانه', 'استنتج الرقم، دوّر الأقراص وافتح'],
  ),
  cipher(
    id: 'cipher',
    title: 'فك الشفرة',
    tagline: 'كل صورة وراها حرف',
    art: 'game_cipher',
    emoji: '🔣',
    color: Color(0xFFB57CFF),
    rules: ['كل صورة مكان حرف، ودايماً نفس الحرف', 'اختر صورة وبعدها الحرف اللي وراها', 'كمّل الجملة قبل لا تخلص غلطاتك'],
  ),
  threads(
    id: 'threads',
    title: 'اربط الخيوط',
    tagline: 'مين كان وين، ومعه إيش؟',
    art: 'game_connect_clues',
    emoji: '🧵',
    color: Color(0xFF3FBF6B),
    rules: ['اقرأ الأدلة واحد واحد', 'حط لكل واحد مكانه والشي اللي معه', 'لما تركب كلها، اربط الخيوط'],
  ),
  mystery(
    id: 'mystery',
    title: 'ملفات القضايا',
    tagline: 'افحص الأدلة واكشف الفاعل',
    art: 'game_mystery_case',
    emoji: '🗂️',
    color: AppColors.gold,
    rules: ['اقرأ القضية والأدلة', 'قارن كلام المشتبه فيهم بالأدلة', 'اختر الفاعل'],
  ),
  genius(
    id: 'genius',
    title: 'تحدي الداهية',
    tagline: 'كم لغز تحل بثلاث قلوب؟',
    art: 'game_genius_challenge',
    emoji: '👑',
    color: AppColors.gold,
    rules: ['ألغاز من كل الألعاب، وكل مرة أصعب', 'عندك 3 قلوب، كل غلطة بقلب', 'حاول تكسر رقمك'],
  );

  const HarbouqGame({
    required this.id,
    required this.title,
    required this.tagline,
    required this.art,
    required this.emoji,
    required this.color,
    required this.rules,
  });

  /// The six there are puzzles of.
  static const puzzles = [eagleEye, witness, liar, safe, cipher, threads];

  /// Stable key used in saved progress and content files.
  final String id;
  final String title;
  final String tagline;
  final String art;
  final String emoji;
  final Color color;

  /// Two or three short lines shown before a level starts.
  final List<String> rules;

  String get asset => 'assets/images/harbouq/games/$art.webp';

  @override
  String get switchName => 'game_$id';

  static HarbouqGame? byId(String id) {
    for (final g in values) {
      if (g.id == id) return g;
    }
    return null;
  }
}

/// Levels used to go by their place in their game, from 0, and saves and
/// challenge codes from then still do. So the levels of that time are named
/// after it (lv1, lv2, lv3…), wherever they stand today.
String levelAt(int place) => 'lv${place + 1}';

/// The place an older version of the game knows [level] by, or null when it
/// never had it.
int? oldPlaceOf(String level) {
  final n = RegExp(r'^lv([1-9]\d?)$').firstMatch(level)?.group(1);
  return n == null ? null : int.parse(n) - 1;
}
