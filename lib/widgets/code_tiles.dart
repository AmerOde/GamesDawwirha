import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import 'slab.dart';

/// The code of a room, a piece for each of its digits. It reads from the left,
/// as a number does.
class CodeTiles extends StatelessWidget {
  const CodeTiles(this.code, {super.key, this.size = 64}) : typing = null;

  /// While somebody writes it: the piece that is next is lit when they are at it.
  const CodeTiles.typing(this.code, {super.key, this.size = 52, required bool this.typing});
  final String code;

  /// How wide a piece is.
  final double size;
  final bool? typing;

  static const digits = 4;
  static double high(double size) => size * 1.18;

  @override
  Widget build(BuildContext context) => Semantics(
    label: code,
    excludeSemantics: true,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Row(mainAxisSize: MainAxisSize.min, spacing: size * .13, children: [for (var i = 0; i < digits; i++) _piece(i)]),
    ),
  );

  Widget _piece(int i) {
    final there = i < code.length, next = typing == true && i == code.length, shown = typing == null;
    final piece = SizedBox(
      width: size,
      height: high(size),
      child: Slab(
        look: shown
            ? SlabLook.violet
            : there
            ? SlabLook.paper
            : SlabLook.night,
        radius: size * .27,
        depth: size * .1,
        rim: shown || next ? AppColors.gold : null,
        wide: 2.6,
        child: Center(
          child: there
              ? Text(
                  code[i],
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: size * .74,
                    height: 1.2,
                    color: shown ? AppColors.gold : AppColors.ink,
                    shadows: [if (shown) const Shadow(color: Color(0xFF9A5A00), offset: Offset(0, 2.5))],
                  ),
                )
              : next
              ? SizedBox(
                  width: 3.5,
                  height: size * .5,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.all(Radius.circular(2))),
                  ),
                ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(begin: 1, end: .15, duration: 520.ms, curve: Curves.easeInOut)
              : null,
        ),
      ),
    );
    if (!shown) return piece;
    return piece.animate(delay: (110 * i).ms).fadeIn(duration: 90.ms).scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack, duration: 420.ms);
  }
}

/// Lets only the digits of a code through, whatever is written or pasted: also
/// those of an Arabic keyboard, and the ones out of a whole invitation.
class CodeDigits extends TextInputFormatter {
  const CodeDigits();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue before, TextEditingValue now) {
    final all = StringBuffer();
    for (final c in now.text.runes) {
      final digit = switch (c) {
        >= 0x30 && <= 0x39 => c - 0x30,
        >= 0x660 && <= 0x669 => c - 0x660,
        >= 0x6F0 && <= 0x6F9 => c - 0x6F0,
        _ => null,
      };
      if (digit != null) all.write(digit);
    }
    final code = '$all'.substring(0, min(all.length, CodeTiles.digits));
    return TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }
}
