import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Demo content for the prototype only. The real game loads players from the
/// setup screen and questions from the bundled pack (GAME_DESIGN.md §7).

class Player {
  Player(this.name, this.emoji, this.color);
  final String name;
  final String emoji;
  final Color color;
  int score = 0;
}

class TriviaQuestion {
  const TriviaQuestion(this.category, this.text, this.answer, this.wrong);
  final String category;
  final String text;
  final String answer;
  final List<String> wrong;
}

List<Player> demoPlayers() => [
  Player('سعود', '😎', AppColors.orange),
  Player('نوف', '🌸', AppColors.turquoise),
  Player('أبو فهد', '🦅', AppColors.gold),
];

/// Every fact here is checked: wrong trivia embarrasses the game.
const demoQuestions = [
  TriviaQuestion('🗺️ جغرافيا', 'وين تقع مدينة البتراء الأثرية؟', 'الأردن', ['عُمان', 'السعودية', 'البحرين']),
  TriviaQuestion('🗺️ جغرافيا', 'وش عاصمة سلطنة عُمان؟', 'مسقط', ['صلالة', 'نزوى', 'صحار']),
  TriviaQuestion('🏙️ معلومات عامة', 'برج خليفة، أطول مبنى بالعالم، في أي مدينة؟', 'دبي', ['أبوظبي', 'الدوحة', 'الرياض']),
  TriviaQuestion('🗺️ جغرافيا', 'أكبر دولة خليجية بالمساحة؟', 'السعودية', ['عُمان', 'الإمارات', 'الكويت']),
  TriviaQuestion('🗺️ جغرافيا', 'وش عاصمة البحرين؟', 'المنامة', ['المحرّق', 'الرفاع', 'مدينة عيسى']),
  TriviaQuestion('🍽️ أكل', 'المنسف هو الأكلة الوطنية لأي بلد؟', 'الأردن', ['الكويت', 'قطر', 'عُمان']),
];
