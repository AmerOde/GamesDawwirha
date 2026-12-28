import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/nav.dart';
import 'package:majlis/widgets/wheel_wipe.dart';

import 'party_helpers.dart' show noAnimations;

/// The wheel that closes over the screen between two parts of a night.
void main() {
  final pressed = <String>[];
  setUp(pressed.clear);

  Future<void> show(WidgetTester tester, String screen, {required int part}) => tester.pumpWidget(
    MaterialApp(
      home: WheelWipe(
        part: part,
        softly: (child) => AnimatedSwitcher(duration: const Duration(milliseconds: 420), child: child),
        child: SizedBox.expand(
          key: ValueKey(screen),
          child: TextButton(onPressed: () => pressed.add(screen), child: Text(screen)),
        ),
      ),
    ),
  );

  Future<void> press(WidgetTester tester) => tester.tapAt(const Offset(400, 100));
  Future<void> wait(WidgetTester tester, double ms) => tester.pump(Duration(milliseconds: ms.round()));

  testWidgets('it closes over the old screen and opens on the new one', (tester) async {
    await show(tester, 'scores', part: 1);
    await press(tester);
    expect(pressed, ['scores']);

    await show(tester, 'wheel', part: 2);
    await wait(tester, 0);
    await wait(tester, WheelWipe.comes - 10);
    expect(find.text('scores'), findsOneWidget);
    expect(find.text('wheel'), findsNothing);
    await press(tester);
    expect(pressed, ['scores'], reason: 'nobody presses twice');

    await wait(tester, 20);
    await wait(tester, 0);
    expect(find.text('scores'), findsNothing);
    expect(find.text('wheel'), findsOneWidget);

    await wait(tester, WheelWipe.open);
    await wait(tester, 0);
    expect(tester.hasRunningAnimations, isFalse);
    await press(tester);
    expect(pressed, ['scores', 'wheel']);
  });

  testWidgets('it opens on the latest, when that changes once more meanwhile', (tester) async {
    await show(tester, 'scores', part: 1);
    await show(tester, 'wheel', part: 2);
    await wait(tester, 100);
    await show(tester, 'poster', part: 3);
    await wait(tester, 100);
    expect(find.text('scores'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('poster'), findsOneWidget);
    expect(find.text('wheel'), findsNothing);
  });

  testWidgets('in the same part the screens change softly', (tester) async {
    await show(tester, 'card', part: 1);
    await show(tester, 'answer', part: 1);
    await wait(tester, 100);
    expect(find.text('card'), findsOneWidget);
    expect(find.text('answer'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('card'), findsNothing);
  });

  testWidgets('it stays away from whoever has turned the animations off', (tester) async {
    noAnimations(tester);
    await show(tester, 'scores', part: 1);
    await show(tester, 'wheel', part: 2);
    await wait(tester, 0);
    expect(find.text('wheel'), findsOneWidget);
  });

  /// The setup, and the game behind its button.
  Future<void> setup(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(onPressed: () => WheelWipe.over(context, () => swapScreen(context, const Text('the game'))), child: const Text('go')),
      ),
    ),
  );

  testWidgets('it also closes over a whole screen, and is gone when the next one is there', (tester) async {
    await setup(tester);
    await tester.tap(find.text('go'));
    await wait(tester, 0);
    await wait(tester, WheelWipe.comes - 10);
    expect((find.text('go').evaluate().length, find.text('the game').evaluate().length), (1, 0));
    await tester.tapAt(tester.getCenter(find.text('go')));
    await wait(tester, 20);
    await wait(tester, 0);
    await wait(tester, 0);
    expect((find.text('go').evaluate().length, find.text('the game').evaluate().length), (0, 1));
    final wheel = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Wheel');
    expect(wheel, findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('the game'), findsOneWidget);
    expect(wheel, findsNothing);
  });

  testWidgets('and there too it is left out with the animations off', (tester) async {
    noAnimations(tester);
    await setup(tester);
    await tester.tap(find.text('go'));
    await wait(tester, 0);
    await wait(tester, 0);
    expect(find.text('the game'), findsOneWidget);
  });
}
