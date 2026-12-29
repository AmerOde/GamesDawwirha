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

  /// The words that can't be read yet are under a cover each.
  Matcher hidden(int words) => paintsExactlyCountTimes(#drawRect, words);

  testWidgets('one word after the other, and set only once', (tester) async {
    await say(tester, 'واحد اثنين ثلاثة أربعة');
    final line = text(tester), set = line.text;
    expect(line.parent, hidden(4));
    // It takes 24 ms a letter, and 22 letters are more than the shortest time.
    await tester.pump(const Duration(milliseconds: 24 * 7));
    expect(line.parent, hidden(3));
    await tester.pump(const Duration(milliseconds: 24 * 11));
    expect(line.parent, hidden(1));
    await tester.pump(const Duration(milliseconds: 24 * 5));
    expect(line.parent, hidden(0));
    expect((text(tester), text(tester).text), (line, set));
  });

  testWidgets('a line that comes later is hidden until then', (tester) async {
    await say(tester, 'لحظة بس', delay: const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 900));
    expect(text(tester).parent, hidden(2));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(text(tester).parent, hidden(0));
  });

  testWidgets('the next line starts over', (tester) async {
    await say(tester, 'أول جملة');
    await tester.pump(const Duration(seconds: 1));
    expect(text(tester).parent, hidden(0));
    await say(tester, 'والجملة الثانية أطول');
    expect(text(tester).parent, hidden(3));
    await tester.pump(const Duration(seconds: 1));
    expect(text(tester).parent, hidden(0));
  });

  testWidgets('without motion all of it is there at once', (tester) async {
    await say(tester, 'واحد اثنين ثلاثة', still: true);
    expect(text(tester).parent, hidden(0));
  });
}
