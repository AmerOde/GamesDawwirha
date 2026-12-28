import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Big golden letters with a thick dark line around them: they can lie on any
/// picture. On one line, smaller where there is no room for that.
class ShowTitle extends StatelessWidget {
  const ShowTitle(this.text, {super.key, this.size = 60, this.color = AppColors.gold});
  final String text;
  final double size;
  final Color color;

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
            pen(const Color(0x66000000), thick * 1.6),
            pen(const Color(0xFF2A0F3A), 1.5),
            Text(
              text,
              textAlign: TextAlign.center,
              // The edge of the letters.
              style: style.copyWith(
                shadows: const [Shadow(color: Color(0xFF9A5A00), offset: Offset(0, 2.5))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
