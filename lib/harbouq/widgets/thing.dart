import 'package:flutter/material.dart';

import '../../widgets/game_icon.dart';
import '../games/eagle_eye.dart' show eyeArt;

/// A thing that is written as an emoji in the content files. It is shown as
/// our own picture of it where there is one.
class Thing extends StatelessWidget {
  const Thing(this.emoji, {super.key, required this.size, this.painted = true});
  final String emoji;
  final double size;

  /// Off for things among others that there are no pictures of: all of them
  /// have to be of one kind.
  final bool painted;

  static const _more = {
    '⏳': GameArt.hourglass,
    '💡': GameArt.bulb,
    '🧠': GameArt.brain,
    '🏆': GameArt.bigTrophy,
    '👑': GameArt.bigCrown,
    '🥇': GameArt.goldMedal,
    '🎖️': GameArt.silverMedal,
    '⚡': GameArt.lightning,
    '⚔️': GameArt.duel,
    '🕵️': GameArt.mystery,
  };

  static String? art(String emoji) => switch (eyeArt[emoji] ?? (emoji == '🏕️' ? 'tent' : null)) {
    final name? => 'assets/images/harbouq/eye/eye_$name.webp',
    null => _more[emoji],
  };

  /// Whether there are pictures of all of them.
  static bool allPainted(Iterable<String> emoji) => emoji.every((e) => art(e) != null);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: switch (painted ? art(emoji) : null) {
      final art? => Image.asset(art, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      null => FittedBox(child: Text(emoji, style: const TextStyle(fontSize: 48))),
    },
  );
}
