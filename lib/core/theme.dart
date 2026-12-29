import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The "سهرة" palette: warm sand, orange, turquoise and gold on a night sky.
abstract final class AppColors {
  static const nightTop = Color(0xFF0F0B26);
  static const nightMid = Color(0xFF221548);
  static const nightBottom = Color(0xFF3A1F55);
  static const dune = Color(0xFF2B1840);
  static const duneFar = Color(0xFF3B2156);

  static const sand = Color(0xFFF6DDB0);
  static const orange = Color(0xFFFF8A3D);
  static const turquoise = Color(0xFF22CDB8);
  static const gold = Color(0xFFFFC83D);
  static const coral = Color(0xFFFF5A64);
  static const cream = Color(0xFFFFF6E6);
  static const ink = Color(0xFF241638);

  static const cardFront = Color(0xFFFFF6E6);
  static const cardBack1 = Color(0xFFFF8A3D);
  static const cardBack2 = Color(0xFFE5532F);
}

abstract final class AppFonts {
  /// Big, playful display font: logo, titles, numbers.
  static const display = 'Lalezar';

  /// Highly readable body font, read from across the majlis.
  static const body = 'Tajawal';

  static const emoji = 'Emoji';

  /// Where a sign comes from that the font of a text lacks. A phone finds one
  /// by itself. In a browser it would come from the net in the middle of the
  /// evening, and all texts would be set anew for it: there it is taken from
  /// the game's own emoji (core/emoji.dart), and as long as those are not here
  /// from a font with nothing but empty places for them.
  static const List<String>? rest = kIsWeb ? [emoji, 'EmojiGaps', display] : null;
}

abstract final class AppTheme {
  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.rest,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.orange,
        brightness: Brightness.dark,
        primary: AppColors.orange,
        secondary: AppColors.turquoise,
        tertiary: AppColors.gold,
        surface: AppColors.nightMid,
      ),
      scaffoldBackgroundColor: AppColors.nightTop,
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.rest, bodyColor: AppColors.cream, displayColor: AppColors.cream),
    );
  }
}

/// Shared text styles. Sizes are deliberately large: the phone is often
/// read by several people at arm's length.
abstract final class AppText {
  static const logo = TextStyle(fontFamily: AppFonts.display, fontFamilyFallback: AppFonts.rest, fontSize: 96, height: 1.1);
  static const title = TextStyle(fontFamily: AppFonts.display, fontFamilyFallback: AppFonts.rest, fontSize: 38, height: 1.25, color: AppColors.cream);
  static const big = TextStyle(fontFamily: AppFonts.display, fontFamilyFallback: AppFonts.rest, fontSize: 30, height: 1.3, color: AppColors.cream);
  static const question = TextStyle(
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.rest,
    fontSize: 27,
    fontWeight: FontWeight.w800,
    height: 1.45,
    color: AppColors.ink,
  );
  static const button = TextStyle(fontFamily: AppFonts.body, fontFamilyFallback: AppFonts.rest, fontSize: 22, fontWeight: FontWeight.w800);
  static const body = TextStyle(
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.rest,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.4,
    color: AppColors.cream,
  );
  static const small = TextStyle(
    fontFamily: AppFonts.body,
    fontFamilyFallback: AppFonts.rest,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.sand,
  );
}
