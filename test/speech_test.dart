import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/host/salloum.dart';

/// A line in a bubble is heard word by word.
void main() {
  Future<void> say(WidgetTester tester, String line, {bool still = false, Duration delay = Duration.zero}) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Center(
          child: SpeechBubble(text: line, delay: delay),
        ),
      ),
    ),
  );

  RenderParagraph text(WidgetTester tester) => tester.renderObject(find.descendant(of: find.byType(SpeechBubble), matching: find.byType(RichText)));

  /// So many lines can be seen, the last of them only in [part] if he is still
  /// at it. Nothing is ever covered up: there is not paper behind all of them.
  Matcher seen(int lines, {bool part = false}) =>
      allOf(paintsExactlyCountTimes(#drawParagraph, lines), paintsExactlyCountTimes(#clipRect, part ? 1 : 0), paintsExactlyCountTimes(#drawRect, 0));

  testWidgets('one word after the other, and set only once', (tester) async {
    await say(tester, 'واحد اثنين ثلاثة أربعة');
    final line = text(tester), set = line.text;
    expect(line.parent, seen(0));
    // It takes 24 ms a letter, and 22 letters are more than the shortest time.
    await tester.pump(const Duration(milliseconds: 24 * 7));
    expect(line.parent, seen(1, part: true));
    await tester.pump(const Duration(milliseconds: 24 * 11));
    expect(line.parent, seen(2, part: true));
    await tester.pump(const Duration(milliseconds: 24 * 5));
    expect(line.parent, seen(1));
    expect((text(tester), text(tester).text), (line, set));
  });

  testWidgets('a line that comes later is hidden until then', (tester) async {
    await say(tester, 'لحظة بس', delay: const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 900));
    expect(text(tester).parent, seen(0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(text(tester).parent, seen(1));
  });

  testWidgets('the next line starts over', (tester) async {
    await say(tester, 'أول جملة');
    await tester.pump(const Duration(seconds: 1));
    expect(text(tester).parent, seen(1));
    await say(tester, 'والجملة الثانية أطول');
    expect(text(tester).parent, seen(0));
    await tester.pump(const Duration(seconds: 1));
    expect(text(tester).parent, seen(1));
  });

  testWidgets('without motion all of it is there at once', (tester) async {
    await say(tester, 'واحد اثنين ثلاثة', still: true);
    expect(text(tester).parent, seen(1));
  });

  // The test font has all letters as wide as they are high, 11 go on a line:
  // the second begins with the letter 11, the third with 23, the fourth with 33.
  const four = 'واحد اثنين ثلاثة أربعة خمسة 60 7 تمانية';

  testWidgets('of the lines below nothing is seen before their time', (tester) async {
    for (final (letters, lines, part) in [(3.0, 1, true), (10.5, 1, false), (12, 2, true), (24, 3, true), (32.5, 3, false), (35, 4, true), (39, 1, false)]) {
      await say(tester, 'سكوت');
      await say(tester, four);
      await tester.pump(Duration(microseconds: (24000 * letters).round()));
      expect(text(tester).parent, seen(lines, part: part), reason: 'after $letters letters');
    }
  });

  testWidgets('it does not move when he is done', (tester) async {
    await say(tester, four);
    final all = text(tester),
        bubble = tester.renderObject<RenderRepaintBoundary>(find.descendant(of: find.byType(SpeechBubble), matching: find.byType(RepaintBoundary)).first);
    final last =
        all.getBoxesForSelection(const TextSelection(baseOffset: 33, extentOffset: 34)).single.top + all.localToGlobal(Offset.zero, ancestor: bubble).dy;
    Future<List<int>> look() async {
      final image = (await tester.runAsync(bubble.toImage))!, bytes = (await tester.runAsync(image.toByteData))!.buffer.asUint8List();
      return bytes.sublist(0, (last.floor() - 3) * image.width * 4);
    }

    await tester.pump(const Duration(milliseconds: 24 * 33));
    expect(all.parent, seen(3));
    final saying = await look();
    await tester.pump(const Duration(seconds: 1));
    expect(all.parent, seen(1));
    expect(await look(), saying);
  });

  testWidgets('who comes on later waits with his first line, and with no other', (tester) async {
    Future<void> talk(String line) => tester.pumpWidget(
      MaterialApp(
        home: Center(child: Talk(line, delay: const Duration(seconds: 1))),
      ),
    );
    await talk('أول جملة');
    await tester.pump(const Duration(milliseconds: 990));
    expect(text(tester).parent, seen(0));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 270));
    expect(text(tester).parent, seen(1));
    await talk('الثانية');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(text(tester).parent, seen(1));
    // Nor does he go on when he is gone.
    await tester.pumpWidget(const SizedBox());
    await talk('ثالثة');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('one bubble goes before the next one comes', (tester) async {
    Future<void> talk(String line) => tester.pumpWidget(MaterialApp(home: Center(child: Talk(line))));
    double big(String line) => tester.widget<ScaleTransition>(find.ancestor(of: find.text(line), matching: find.byType(ScaleTransition)).first).scale.value;
    await talk('قديم');
    await tester.pump(const Duration(seconds: 1));
    await talk('جديد');
    expect((big('قديم'), big('جديد')), (1, 0));
    for (var ms = 0; ms < 360; ms += 10) {
      expect(min(big('قديم'), big('جديد')), lessThan(.05), reason: 'after $ms ms');
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();
    expect(find.text('قديم'), findsNothing);
    expect(big('جديد'), 1);
  });
}
