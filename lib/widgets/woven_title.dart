import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'sadu.dart';
import 'show_title.dart';

/// The name of a part of a screen between two woven strips.
class WovenTitle extends StatelessWidget {
  const WovenTitle(this.text, {super.key, this.size = 29}) : _paper = false;

  /// On the paper of a card: smaller and without the thick line around it.
  const WovenTitle.onPaper(this.text, {super.key, this.size = 20}) : _paper = true;
  final String text;
  final double size;
  final bool _paper;

  static const ink = Color(0xFF8A5520);
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    final strip = Expanded(
      child: SizedBox(
        height: _paper ? 9 : 13,
        child: CustomPaint(painter: _StripPainter(_paper ? const Color(0x80C07A2A) : const Color(0x99FFC83D))),
      ),
    );
    return LayoutBuilder(
      builder: (_, c) => Row(
        spacing: _gap,
        children: [
          strip,
          ConstrainedBox(
            // A long one gets smaller: some of the weave is always there.
            constraints: BoxConstraints(maxWidth: max(0, c.maxWidth - 2 * (_gap + 24))),
            child: _paper
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      text,
                      style: AppText.big.copyWith(fontSize: size, height: 1.2, color: ink),
                    ),
                  )
                : ShowTitle(text, size: size),
          ),
          strip,
        ],
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  const _StripPainter(this.thread);
  final Color thread;

  @override
  void paint(Canvas canvas, Size size) => Sadu.strip(canvas, Offset.zero & size, thread);

  @override
  bool shouldRepaint(_StripPainter old) => old.thread != thread;
}
