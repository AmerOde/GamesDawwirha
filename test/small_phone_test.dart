import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/game/models.dart';

import 'fonts.dart';
import 'long_texts.dart';
import 'party_walk.dart';
import 'phone.dart';

/// Whole parties on small phones, with the longest texts of all the packs and
/// the longest names a group can have: everything has to fit, every button has
/// to be there to press, and no letters may get too small to read.
///
/// A new question that is too long for its card fails here. The rest of the
/// app is in small_screens_test.dart.
void main() {
  setUpAll(loadAppFonts);
  late final bank = longestBank();

  Future<void> party(WidgetTester tester, Size size, EdgeInsets bars, int players, GameMode mode, GameLength length, {double letters = 1}) async {
    final phone = Phone(
      tester,
      size: size,
      bars: bars,
      letters: letters,
      name: '${size.width.round()}x${size.height.round()}-$letters-$players-${mode.name}-${length.name}',
    );
    await PartyWalk(
      phone,
      roster: [
        for (var i = 0; i < players; i++) Player(id: i + 1, name: longNames[i], emoji: playerEmojis[i], color: playerColors[i], avatar: playerAvatars[i]),
      ],
      settings: GameSettings(mode: mode, length: length),
      bank: bank,
      luck: players * 7 + mode.index,
    ).play();
    expect(phone.problems, isEmpty);
  }

  group('with just enough room', () {
    for (final players in [1, 2, 4, 5, 10]) {
      for (final mode in [GameMode.solo, if (players >= 4) GameMode.teams]) {
        for (final length in [GameLength.short, GameLength.long]) {
          testWidgets('$players, ${mode.name}, ${length.name}', (tester) async {
            await party(tester, const Size(360, 778), const EdgeInsets.symmetric(vertical: 24), players, mode, length);
          });
        }
      }
    }
  });

  for (final (what, size, bars, letters) in const [
    ('an old small phone', Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), 1.0),
    ('a phone inside the browser of another app', Size(393, 640), EdgeInsets.zero, 1.0),
    ('a tall phone', Size(412, 915), EdgeInsets.only(top: 24, bottom: 48), 1.0),
    ('big letters', Size(360, 778), EdgeInsets.symmetric(vertical: 24), 1.3),
  ]) {
    group('on $what', () {
      for (final (players, mode, length) in const [
        (2, GameMode.solo, GameLength.short),
        (5, GameMode.teams, GameLength.long),
        (10, GameMode.solo, GameLength.long),
      ]) {
        testWidgets('$players, ${mode.name}, ${length.name}', (tester) async {
          await party(tester, size, bars, players, mode, length, letters: letters);
        });
      }
    });
  }
}
