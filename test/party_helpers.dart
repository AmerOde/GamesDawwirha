import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';

import 'content_helpers.dart';

/// All the app's own questions.
final wholeBank = QuestionBank({for (final kind in ContentKind.values) kind: itemsOf(kind)});

/// [seconds] go by with frames, as in play.
Future<void> wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// All that the hand feels from now on: after how many milliseconds, and how
/// hard. The light touch of a button is left out.
List<(int, String)> feel(WidgetTester tester) {
  final felt = <(int, String)>[], from = tester.binding.clock.now(), messages = tester.binding.defaultBinaryMessenger;
  messages.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    final how = '${call.arguments}'.split('.').last;
    if (call.method == 'HapticFeedback.vibrate' && (how == 'heavyImpact' || how == 'mediumImpact')) {
      felt.add((tester.binding.clock.now().difference(from).inMilliseconds, how));
    }
    return null;
  });
  addTearDown(() => messages.setMockMethodCallHandler(SystemChannels.platform, null));
  return felt;
}

/// The phone of someone who has turned the animations off.
void noAnimations(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// A real سهرة on the game screen, with nothing in it but [round].
class Party {
  Party(this.tester, RoundType round, {int players = 3, Map<int, Team> teams = const {}, List<String>? names, ContentPack? theme}) {
    game.start(
      roster: [for (var i = 0; i < players; i++) Player(id: i + 1, name: names?[i] ?? 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
      settings: GameSettings(mode: teams.isEmpty ? GameMode.solo : GameMode.teams, rounds: {round}, length: GameLength.short, bets: false),
      teams: teams,
      bank: wholeBank,
      theme: theme,
    );
  }

  final WidgetTester tester;
  final box = ProviderContainer(overrides: [gameProvider.overrideWith(() => GameController(random: Random(4)))]);
  GameController get game => box.read(gameProvider.notifier);
  GameState? get state => box.read(gameProvider);

  /// Opens the game screen over another page, as in the app.
  Future<void> open() async {
    await tester.binding.setSurfaceSize(const Size(450, 800));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: box,
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Directionality(textDirection: TextDirection.rtl, child: GameScreen()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await wait(tester, 2);
  }

  /// The game screen alone, at its very first frame.
  Future<void> begin() async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: box,
        child: const MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: GameScreen()),
        ),
      ),
    );
  }

  Future<void> tap(Finder f) async {
    await tester.tap(f);
    await tester.pump();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    box.dispose();
    expect(tester.takeException(), isNull);
  }
}
