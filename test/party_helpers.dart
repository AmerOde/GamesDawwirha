import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// A real سهرة on the game screen, with nothing in it but [round].
class Party {
  Party(this.tester, RoundType round, {int players = 3}) {
    game.start(
      roster: [for (var i = 0; i < players; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
      settings: GameSettings(rounds: {round}, length: GameLength.short, bets: false),
      teams: const {},
      bank: wholeBank,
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
