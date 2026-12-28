import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/game/scoreboard_view.dart';
import 'package:majlis/features/host/salloum.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';

/// What سلّوم says over the scores.
void main() {
  final roster = [
    for (final (i, name) in ['خالد', 'نورة', 'فهد'].indexed) Player(id: i + 1, name: name, emoji: playerEmojis[i], color: playerColors[i]),
  ];

  GameState after(int round, List<int> scores, {bool wheel = true}) => GameState(
    settings: GameSettings(rounds: const {RoundType.trivia}, wheel: wheel),
    roster: roster,
    teams: const {},
    stats: {for (final (i, score) in scores.indexed) i + 1: PlayerStats(score: score)},
    plan: List.filled(5, RoundType.trivia),
    roundIndex: round - 1,
    turnOrder: roster,
    turnIndex: roster.length - 1,
    phase: GamePhase.roundScores,
  );

  /// All that he may say there: he picks one of many.
  Future<Set<String>> lines(WidgetTester tester, GameState game) async {
    final said = <String>{};
    for (var i = 0; i < 60; i++) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: ScoreboardView(key: ValueKey(i), game: game),
            ),
          ),
        ),
      );
      said.add(tester.widget<SpeechBubble>(find.byType(SpeechBubble)).text);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    return said;
  }

  testWidgets('he warns of the wheel when it comes, and only who has to spin it', (tester) async {
    final wheel = contains(contains('العجلة'));
    final before = await lines(tester, after(2, [300, 200, 100]));
    expect(before, wheel);
    expect(before.where((l) => l.contains('العجلة')), everyElement(contains('فهد')));
    expect(await lines(tester, after(2, [300, 200, 100], wheel: false)), isNot(wheel), reason: 'it is off');
    expect(await lines(tester, after(3, [300, 200, 100])), isNot(wheel), reason: 'the duel comes next');
    expect(await lines(tester, after(2, [300, 100, 100])), isNot(wheel), reason: 'two are last');
  });
}
