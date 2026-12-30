import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/host/salloum.dart';

import 'fonts.dart';

/// The letters of the game's own font reach out of their places: of a word that
/// was not said yet, not even a dot may be seen.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('of the words to come not even a dot is there', (tester) async {
    // Words that end in a letter with a tail.
    for (final line in ['كل واحد يكتب اسمه ويختار', 'هلا والله نورتوا المجلس يا جماعة الخير', 'خلّوا الجوال يدور بينكم على مهل']) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(line),
          home: Center(child: SpeechBubble(text: line)),
        ),
      );
      final first = line.indexOf(' '), time = const Duration(milliseconds: 24) * first;
      await tester.pump(time);
      final text = tester.renderObject<RenderParagraph>(find.descendant(of: find.byType(SpeechBubble), matching: find.byType(RichText)));
      final bubble = tester.renderObject<RenderRepaintBoundary>(find.descendant(of: find.byType(SpeechBubble), matching: find.byType(RepaintBoundary)).first);
      final at = text.localToGlobal(Offset.zero, ancestor: bubble);
      final said = text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: first)).single.toRect().shift(at);
      final image = (await tester.runAsync(() => bubble.toImage(pixelRatio: 2)))!, bytes = (await tester.runAsync(image.toByteData))!;
      final ink = <Offset>[];
      for (var y = at.dy.ceil() * 2; y < (at.dy + text.size.height).floor() * 2; y++) {
        for (var x = 0; x < (at.dx + text.size.width).floor() * 2; x++) {
          // The first word may be there, with all that reaches out of it.
          if (said.inflate(5).contains(Offset(x / 2, y / 2))) continue;
          if (bytes.getUint8((y * image.width + x) * 4) < 200) ink.add(Offset(x / 2, y / 2));
        }
      }
      expect(ink, isEmpty, reason: line);
    }
  });
}
