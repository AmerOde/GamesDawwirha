import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'telemetry.dart';
import 'theme.dart';

/// A phone has emoji of its own. A browser has none that Flutter could write,
/// so there the game brings them along: the ones it writes and no others
/// (tool/emoji_font.mjs cuts them out). Nothing waits for them: until they are
/// here their places are empty, see [AppFonts.rest].
Future<void> loadEmoji() async {
  if (!kIsWeb) return;
  for (var wait = 2; ; wait = min(wait * 2, 60)) {
    try {
      return await (FontLoader(AppFonts.emoji)..addFont(rootBundle.load('assets/fonts/Emoji.ttf'))).load();
    } catch (e, st) {
      if (wait == 2) Telemetry.error(e, st, where: 'emoji font');
      await Future<void>.delayed(Duration(seconds: wait));
    }
  }
}
