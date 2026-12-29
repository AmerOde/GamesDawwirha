// The answers on their buttons: all of the words, big enough, and never under
// the coin that says which one is right.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/theme.dart';
import 'package:majlis/widgets/answer_slab.dart';
import 'package:majlis/widgets/fit.dart';
import 'package:majlis/widgets/medal.dart';

import 'fonts.dart';
import 'party_helpers.dart' show wholeBank;

void main() {
  setUpAll(loadAppFonts);

  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.build(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(child: Center(child: child)),
      ),
    ),
  );

  /// How much of their size the letters of [text] keep.
  double kept(WidgetTester tester, Finder text) => tester.getRect(text).height / tester.renderObject<RenderBox>(text).size.height;

  final all = {
    for (final TriviaItem(:answer, :wrong) in wholeBank.of(ContentKind.trivia)) ...[answer, ...wrong],
  }.where((text) => text.length > 6).toList();

  // The least room they get on any phone, and more of it.
  for (final (wide, high) in [(151.0, 66.0), (184.0, 74.0)]) {
    testWidgets('no answer of the quiz is under its coin or in tiny letters, $wide wide', (tester) async {
      for (var from = 0; from < all.length; from += 100) {
        final some = all.skip(from).take(100).toList();
        await show(
          tester,
          SingleChildScrollView(
            child: Column(
              spacing: 16,
              children: [
                for (final text in some)
                  SizedBox(
                    width: wide,
                    height: high,
                    child: AnswerSlab(key: ValueKey(text), text: text, place: 0, state: AnswerState.right),
                  ),
              ],
            ),
          ),
        );
        for (final text in some) {
          Finder of(Type type) => find.descendant(of: find.byKey(ValueKey(text)), matching: find.byType(type));
          final words = find.descendant(of: of(FitText), matching: find.byType(RichText));
          expect(tester.getRect(words).right, lessThanOrEqualTo(tester.getRect(of(Medal)).left), reason: text);
          expect(kept(tester, words), greaterThan(.55), reason: text);
        }
      }
    });
  }

  testWidgets('a picture in place of the words keeps its size', (tester) async {
    const picture = SizedBox.square(dimension: 50, key: ValueKey('picture'));
    // One of four beside each other on the smallest phone.
    await show(tester, const SizedBox(width: 68, height: 88, child: AnswerSlab(picture: picture, place: 0)));
    expect(tester.getSize(find.byKey(picture.key!)), const Size.square(50));
    expect(tester.getCenter(find.byKey(picture.key!)).dx, tester.getCenter(find.byType(AnswerSlab)).dx);
  });

  testWidgets('a long answer takes two lines before its letters get small', (tester) async {
    const style = TextStyle(fontFamily: AppFonts.body, fontSize: 24, height: 1.2);
    Future<(double, bool)> fit(String text, Size room) async {
      await show(
        tester,
        SizedBox.fromSize(
          size: room,
          child: Center(child: FitText(text, style: style, line: .84)),
        ),
      );
      final words = find.text(text), high = tester.renderObject<RenderBox>(words).size.height;
      expect(tester.getRect(words).width, lessThanOrEqualTo(room.width + .01), reason: text);
      expect(tester.getRect(words).height, lessThanOrEqualTo(room.height + .01), reason: text);
      return (kept(tester, words), high > 40);
    }

    expect(await fit('قطر', const Size(103, 56)), (1.0, false));
    // One word cannot be broken: it gets smaller.
    final (word, lines) = await fit('الأوروغواي', const Size(103, 56));
    expect((word > .84 && word < 1, lines), (true, false));
    final (two, twoLines) = await fit('الخيوط الحمراء', const Size(103, 56));
    expect(two, moreOrLessEquals(.84));
    expect(twoLines, isTrue);
    // Where there is room for all of it, it stays on one.
    expect(await fit('الخيوط الحمراء', const Size(240, 56)), (1.0, false));
  });
}
