import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The content page is for long hours of reading and typing on a computer: ink
/// on paper, in the game's own letters.
abstract final class Look {
  static const paper = Color(0xFFFAF5EB);
  static const line = Color(0xFFE6DBC7);
  static const ink = AppColors.ink;
  static const soft = Color(0xFF6E6180);
  static const picked = Color(0xFFFFEBD2);
  static const accent = Color(0xFFC24C14);
  static const good = Color(0xFF0B7A6E);
  static const bad = Color(0xFFBD2B38);
  static const news = Color(0xFF8A6000);

  static const title = TextStyle(fontFamily: AppFonts.display, fontSize: 24, height: 1.3, color: ink);
  static const heading = TextStyle(fontFamily: AppFonts.body, fontSize: 16, fontWeight: FontWeight.w800, height: 1.4, color: ink);
  static const body = TextStyle(fontFamily: AppFonts.body, fontSize: 15, fontWeight: FontWeight.w500, height: 1.5, color: ink);
  static const small = TextStyle(fontFamily: AppFonts.body, fontSize: 13, fontWeight: FontWeight.w500, height: 1.45, color: soft);

  static ThemeData theme() {
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color, width: width),
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: AppFonts.body,
      fontFamilyFallback: AppFonts.rest,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.orange,
        primary: ink,
        onPrimary: Colors.white,
        primaryContainer: picked,
        onPrimaryContainer: ink,
        secondary: accent,
        secondaryContainer: picked,
        onSecondaryContainer: ink,
        tertiaryContainer: picked,
        onTertiaryContainer: ink,
        surface: Colors.white,
        surfaceContainer: Colors.white,
        surfaceContainerHigh: Colors.white,
        surfaceContainerHighest: paper,
        onSurface: ink,
        onSurfaceVariant: soft,
        error: bad,
      ),
      datePickerTheme: const DatePickerThemeData(headerHeadlineStyle: title),
      scaffoldBackgroundColor: paper,
      dividerColor: line,
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        border: border(line),
        enabledBorder: border(line),
        focusedBorder: border(accent, 1.6),
        labelStyle: small,
        helperStyle: small,
        counterStyle: small,
      ),
    );
  }
}

/// A white sheet with something on it.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.edge = Look.line, this.color = Colors.white});
  final Widget child;
  final EdgeInsets padding;
  final Color edge;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: edge),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// Something to know, in the color of what it is.
class Note extends StatelessWidget {
  const Note(this.lines, {super.key, this.color = Look.news, this.icon = Icons.info_outline_rounded, this.action});
  final List<String> lines;
  final Color color;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Sheet(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    edge: color.withValues(alpha: .45),
    color: Color.alphaBlend(color.withValues(alpha: .07), Colors.white),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 19, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectionArea(
                child: Text(
                  lines.join('\n'),
                  style: Look.body.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ),
              if (action case final action?) Padding(padding: const EdgeInsets.only(top: 8), child: action),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A small word on a color: «جديد», «3 أخطاء».
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: color.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      style: Look.small.copyWith(color: color, fontSize: 12, fontWeight: FontWeight.w800),
    ),
  );
}

/// Asks before doing what can't be undone.
Future<bool> sure(BuildContext context, {required String title, required String text, required String yes}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: Look.title),
        content: SizedBox(width: 440, child: Text(text, style: Look.body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا، ارجع')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(yes)),
        ],
      ),
    ) ??
    false;

void say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, width: 480));
