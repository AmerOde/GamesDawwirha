import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/result/result_card.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    // Real fonts, so text widths match the device rather than the test font.
    await loadFont('Lalezar', ['Lalezar-Regular.ttf']);
    await loadFont('Tajawal', ['Tajawal-Medium.ttf', 'Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf']);
  });

  // Ten players use the compact card; four get the lantern frame.
  for (final count in [10, 4]) {
    testWidgets('the result card exports as a 1080×1920 story image without overflow ($count players)', (tester) async {
      final r = [
        for (var i = 0; i < count; i++) Player(id: i + 1, name: 'لاعب طويل الاسم ${i + 1}', emoji: playerEmojis[i], color: playerColors[i]),
      ];
      final game = GameState(
        settings: const GameSettings(),
        roster: r,
        teams: const {},
        stats: {
          for (final p in r)
            p.id: PlayerStats(
              score: p.id * 100,
              votesReceived: p.id,
              wordsGuessed: count + 1 - p.id,
              correct: 2,
              answered: 3,
              majorityVotes: 1,
              proverbsWon: p.id % 3,
            ),
        },
        plan: const [RoundType.trivia],
        roundIndex: 0,
        turnOrder: r,
        turnIndex: 0,
        phase: GamePhase.finished,
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: FittedBox(
              child: RepaintBoundary(
                key: key,
                child: ResultCard(game: game, date: DateTime(2026, 12, 9)),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(() => box.toImage(pixelRatio: 1080 / ResultCard.size.width));
      expect(image!.width, 1080);
      expect(image.height, 1920);
      final out = Platform.environment['CARD_PNG'];
      if (out != null) {
        final png = await tester.runAsync(() => image.toByteData(format: ImageByteFormat.png));
        File(out).writeAsBytesSync(png!.buffer.asUint8List());
      }
    });
  }
}
