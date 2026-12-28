import 'package:flutter/material.dart';

import '../core/remote.dart';
import '../core/theme.dart';

/// The eight brain games of عالم حربوق.
enum HarbouqGame implements Switchable {
  liar(
    id: 'liar',
    title: 'مين الكذّاب؟',
    tagline: 'كل واحد يحلف إنه صادق',
    art: 'game_who_is_lying',
    emoji: '🤥',
    color: AppColors.coral,
    rules: ['اقرأ القصة وكلام كل واحد', 'واحد بس يكذب، وكلامه يناقض الحقايق', 'اختر الكذّاب قبل لا يخلص الوقت'],
  ),
  mystery(
    id: 'mystery',
    title: 'القضية الغامضة',
    tagline: 'افحص الأدلة واكشف الفاعل',
    art: 'game_mystery_case',
    emoji: '🗂️',
    color: AppColors.gold,
    rules: ['اقرأ القضية والأدلة', 'قارن كلام المشتبه فيهم بالأدلة', 'اختر الفاعل'],
  ),
  eagleEye(
    id: 'eagle_eye',
    title: 'عين الصقر',
    tagline: 'فيه فرق بين الصورتين',
    art: 'game_eagle_eye',
    emoji: '🦅',
    color: Color(0xFF4F8CFF),
    rules: ['قارن الصورتين', 'اضغط على كل فرق تلقاه في الصورة الثانية', 'الضغط العشوائي محسوب عليك'],
  ),
  trick(
    id: 'trick',
    title: 'خدعة حربوق',
    tagline: 'لا تصدّق عيونك',
    art: 'game_harbouq_trick',
    emoji: '🎩',
    color: Color(0xFFB57CFF),
    rules: ['ركّز في الخدعة من أولها', 'حربوق بيحاول يلخبطك', 'اختر الجواب قبل لا يخلص الوقت'],
  ),
  memory(
    id: 'memory',
    title: 'ذاكرتك حديد؟',
    tagline: 'اقلب وطابق',
    art: 'game_memory',
    emoji: '🧠',
    color: AppColors.turquoise,
    rules: ['اقلب بطاقتين كل مرة', 'إذا تطابقوا يضلون مكشوفين', 'طابقها كلها بأقل محاولات'],
  ),
  connect(
    id: 'connect',
    title: 'اربطها ببعض',
    tagline: 'كل شي وله صاحب',
    art: 'game_connect_clues',
    emoji: '🔗',
    color: Color(0xFF3FBF6B),
    rules: ['اختر عنصر من اليمين', 'بعدين اختر اللي يناسبه من اليسار', 'اربطها كلها صح'],
  ),
  missing(
    id: 'missing',
    title: 'وش الناقص؟',
    tagline: 'لاحظ زين قبل لا يختفي',
    art: 'game_missing_item',
    emoji: '🧩',
    color: AppColors.orange,
    rules: ['احفظ الأغراض اللي قدامك', 'بيختفي واحد منها', 'اختر الغرض الناقص'],
  ),
  genius(
    id: 'genius',
    title: 'تحدي الداهية',
    tagline: 'الاختبار الأخير',
    art: 'game_genius_challenge',
    emoji: '👑',
    color: AppColors.gold,
    rules: ['أسئلة من كل الألعاب', 'عندك ٣ قلوب، كل غلطة بقلب', 'المساعدات محدودة، استخدمها بعقل'],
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
