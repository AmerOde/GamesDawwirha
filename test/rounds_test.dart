import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/features/host/salloum.dart';
import 'package:majlis/features/rounds/registry.dart';
import 'package:majlis/features/rounds/round_spec.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/widgets/background_theme.dart';
import 'package:majlis/widgets/night_background.dart';

import 'fonts.dart';
import 'party_helpers.dart';

/// A round of a سهرة that is about to begin: the first, or the last, where the
/// points count double.
GameState _night(RoundType round, {bool last = false}) {
  final roster = [for (var i = 0; i < 3; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])];
  return GameState(
    settings: const GameSettings(),
    roster: roster,
    teams: const {},
    stats: const {},
    plan: [round, round],
    roundIndex: last ? 1 : 0,
    turnOrder: roster,
    turnIndex: 0,
    phase: GamePhase.roundIntro,
  );
}

/// What every round has to have, so that a new one can't be left half done.
void main() {
  setUpAll(loadAppFonts);

  final rounds = [
    for (final t in RoundType.values)
      if (t.plannable) t,
  ];

  test('the players can pick every round', () => expect([...GameSettings.allRounds], rounds));

  for (final t in RoundType.values) {
    test('${t.name} has its lines, its rules and its picture', () {
      final RoundSpec(:intro, :art) = t.spec;
      expect(intro.length, greaterThanOrEqualTo(5), reason: 'enough not to hear the same one every time');
      expect(intro.toSet(), hasLength(intro.length));
      expect(File(art).existsSync(), isTrue, reason: art);
      for (final last in [false, true]) {
        expect(t.spec.rules(_night(t, last: last)), t.plannable ? isNotEmpty : isEmpty);
      }
    });
  }

  test('the rules give the points of the last round when it is the last', () {
    for (final (t, points) in [
      (RoundType.whoAmongUs, PartyNumbers.whoPoints),
      (RoundType.actIt, PartyNumbers.actPoints),
      (RoundType.actIt, PartyNumbers.twistPoints),
      (RoundType.proverb, PartyNumbers.proverbPoints),
    ]) {
      for (final (last, times) in [(false, 1), (true, PartyNumbers.lastRoundTimes)]) {
        final number = RegExp('(?<!\\d)${points * times}(?!\\d)');
        expect(t.spec.rules(_night(t, last: last)).where(number.hasMatch), hasLength(1), reason: '${t.name} ×$times: ${points * times}');
      }
    }
  });

  for (final t in rounds) {
    testWidgets('${t.name}: سلّوم presents it, and the place stays the same to the end', (tester) async {
      final p = Party(tester, t);
      GameScene? place() => tester.widget<NightBackground>(find.byType(NightBackground)).scene;
      await p.open();
      expect(find.text(t.label), findsOneWidget);
      expect(t.spec.intro, contains(tester.widget<SpeechBubble>(find.byType(SpeechBubble)).text));
      for (final rule in t.spec.rules(p.state!)) {
        expect(find.text(rule), findsOneWidget);
      }
      expect(place(), t.spec.scene);
      p.game.beginRound();
      await tester.pump();
      await wait(tester, 1);
      if (t.perTurn) {
        expect(p.state!.phase, GamePhase.passPhone);
        expect(place(), t.spec.scene);
        p.game.beginTurn();
        await tester.pump();
        await wait(tester, 1);
      }
      expect(p.state!.phase, t.perTurn ? GamePhase.turn : GamePhase.playing);
      expect(place(), t.spec.scene);
      await p.close();
    });
  }

  testWidgets('in a pack سلّوم presents a round with words from its world', (tester) async {
    const lines = ['مين فينا ياخذ العيدية ويختفي؟', 'مين فينا أول من يلبس الجديد؟'];
    const eid = ContentPack(id: 'eid', name: 'العيد', emoji: '🎊', has: {'who', 'act'}, says: {'who': lines});
    for (final (round, says) in [(RoundType.whoAmongUs, lines), (RoundType.actIt, RoundType.actIt.spec.intro)]) {
      final p = Party(tester, round, theme: eid);
      await p.open();
      expect(says, contains(tester.widget<SpeechBubble>(find.byType(SpeechBubble)).text));
      await p.close();
    }
  });
}
