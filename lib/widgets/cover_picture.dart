import 'dart:math';

import 'package:flutter/material.dart';

import 'game_icon.dart';

/// The big picture of a round, three wide to two high. It fills its box, and
/// what doesn't fit is cut off around [alignment].
class CoverPicture extends StatelessWidget {
  const CoverPicture(this.asset, {super.key, required this.emoji, this.art, this.alignment = Alignment.center});

  /// Without one, the small picture is shown on a purple ground: its [art], or
  /// else its [emoji].
  final String? asset;
  final String emoji;
  final String? art;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final plain = DecoratedBox(
        decoration: const BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF6A3FC4), Color(0xFF2C1766)], radius: .8)),
        child: Center(
          child: GameIcon(emoji: emoji, asset: art, size: box.maxHeight * .55),
        ),
      );
      if (asset == null) return plain;
      return Image.asset(
        asset!,
        width: box.maxWidth,
        height: box.maxHeight,
        fit: BoxFit.cover,
        alignment: alignment,
        // As wide as the picture is drawn, also where its sides are cut off.
        cacheWidth: (max(box.maxWidth, box.maxHeight * 1.5) * MediaQuery.devicePixelRatioOf(context)).round().clamp(1, 1200),
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => plain,
      );
    },
  );
}
