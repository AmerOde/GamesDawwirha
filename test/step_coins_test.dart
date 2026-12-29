import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/widgets/round_progress.dart';
import 'package:majlis/widgets/step_coins.dart';

/// The coins at the top of a round are pictures: whoever has the phone read
/// the screen to them hears where the game is, not the numbers on the coins.
void main() {
  Future<List<String>> heard(WidgetTester tester, Widget coins) async {
    final reader = tester.ensureSemantics();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: coins),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final said = <String>[];
    void visit(SemanticsNode node) {
      if (node.label.isNotEmpty) said.add(node.label);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ?? tester.getSemantics(find.byWidget(coins)));
    await tester.pumpWidget(const SizedBox());
    reader.dispose();
    return said;
  }

  testWidgets('the step it is at, of how many', (tester) async {
    expect(await heard(tester, const StepCoins(count: 5, index: 0)), ['1 من 5']);
    expect(await heard(tester, const StepCoins(count: 5, index: 3, marks: [true, false, true])), ['4 من 5']);
    expect(await heard(tester, const StepCoins(count: 5, index: 5)), ['5 من 5'], reason: 'all of it is done');
  });

  testWidgets('the plate of the rounds says it once', (tester) async {
    expect(await heard(tester, const RoundProgress(current: 1, total: 4)), ['الجولة 2 / 4']);
    expect(await heard(tester, const RoundProgress(current: 1, total: 4, allDone: true)), ['الجولة 2 / 4']);
  });
}
