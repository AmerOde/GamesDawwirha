import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'game_icon.dart';

/// The name of a screen in golden letters, with its picture before it.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key, this.art, this.icon, this.size = 38});
  final String text;
  final String? art;

  /// Where there is no picture of it.
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (art != null || icon != null) ...[
          if (icon != null) Icon(icon, size: size * 1.05, color: AppColors.turquoise) else GameIcon(emoji: '', asset: art, size: size),
          SizedBox(width: size * .18),
        ],
        ShowTitle(text, size: size),
      ],
    ),
  );
}

/// Big golden letters with a thick dark line around them: they can lie on any
/// picture. On one line, smaller where there is no room for that.
class ShowTitle extends StatelessWidget {
  const ShowTitle(this.text, {super.key, this.size = 60, this.color = AppColors.gold, this.edge = const Color(0xFF9A5A00)});

  /// In cream: it goes with the color of any player.
  const ShowTitle.cream(this.text, {super.key, this.size = 40}) : color = AppColors.cream, edge = const Color(0xFFB98F6B);
  final String text;
  final double size;
  final Color color;

  /// The lower edge of the letters: a darker [color].
  final Color edge;

  @override
  Widget build(BuildContext context) {
    final thick = size * .072, style = AppText.logo.copyWith(fontSize: size, height: 1.15, color: color);
    // The line is the same letters, written with a thick pen under them. It is
    // two more texts to draw, where a ring of shadows would be fourteen: the
    // title grows and shrinks as it lands, and is drawn anew in every frame.
    Widget pen(Color ink, double down) => Transform.translate(
      offset: Offset(0, down),
      child: ExcludeSemantics(
        child: RichText(
          textAlign: TextAlign.center,
          textScaler: MediaQuery.textScalerOf(context),
          text: TextSpan(
            text: text,
            style: style.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeJoin = StrokeJoin.round
                ..strokeWidth = 2 * thick
                ..color = ink,
            ),
          ),
        ),
      ),
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        // The line around the letters is outside of their box.
        padding: EdgeInsets.fromLTRB(thick, thick * .4, thick, thick * 2),
        child: Stack(
          alignment: Alignment.center,
          children: [
            pen(const Color(0x66000000), min(thick * 1.6, 9)),
            pen(const Color(0xFF2A0F3A), 1.5),
            Text(
              text,
              textAlign: TextAlign.center,
              style: style.copyWith(
                shadows: [Shadow(color: edge, offset: const Offset(0, 2.5))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
