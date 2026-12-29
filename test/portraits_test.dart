import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/cases/case_screen.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/features/result/result_card.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/online_setup.dart';
import 'package:majlis/online/room_faces.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_helpers.dart';
import 'fonts.dart';
import 'party_helpers.dart';
import 'party_walk.dart';
import 'phone.dart';

/// Whoever has a portrait is known by it on every screen. The emoji kept for
/// when they switch must never show: nobody would know who that is.
void main() {
  setUpAll(loadAppFonts);

  /// Emoji that are nowhere else in the game.
  const kept = ['🛸', '🧿', '🪐', '🦩'];
  Player player(int i, {bool portrait = true}) =>
      Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: kept[i], color: playerColors[i], avatar: portrait ? playerAvatars[i] : null);

  Iterable<String> texts(WidgetTester tester) =>
      tester.widgetList<Text>(find.byType(Text, skipOffstage: false)).map((t) => t.data ?? t.textSpan!.toPlainText());

  /// A phone on which none of the kept emoji may ever show.
  Phone phoneOf(WidgetTester tester) => Phone(
    tester,
    onScreen: (screen) {
      for (final t in texts(tester)) {
        expect(kept.any(t.contains), isFalse, reason: '«$t» on: $screen');
      }
    },
  );

  for (final mode in GameMode.values) {
    for (final rounds in [GameSettings.allRounds.take(3).toSet(), GameSettings.allRounds.skip(3).toSet()]) {
      testWidgets('all through a سهرة (${mode.name}, ${rounds.map((r) => r.name).join(', ')})', (tester) async {
        await PartyWalk(
          phoneOf(tester),
          roster: [for (var i = 0; i < 4; i++) player(i)],
          settings: GameSettings(rounds: rounds, mode: mode, length: GameLength.short),
          bank: wholeBank,
        ).play();
      });
    }
  }

  testWidgets('and whoever chose an emoji is known by that', (tester) async {
    final seen = <String>{};
    final phone = Phone(
      tester,
      onScreen: (screen) {
        for (final t in texts(tester)) {
          expect(kept.skip(1).any(t.contains), isFalse, reason: '«$t» on: $screen');
          if (t.contains(kept.first)) seen.add(screen);
        }
      },
    );
    await PartyWalk(
      phone,
      roster: [for (var i = 0; i < 4; i++) player(i, portrait: i != 0)],
      settings: const GameSettings(rounds: {RoundType.trivia}, length: GameLength.short),
      bank: wholeBank,
    ).play();
    expect(seen, containsAll(['trivia question', 'scores', 'bet', 'bets shown', 'winner']));
  });

  testWidgets('in a case they solve together', (tester) async {
    final c = CaseFile.fromJson(contentFile('cases_base.json').json.objects('items').first);
    final box = ProviderContainer(
      overrides: [
        rosterProvider.overrideWith(() => _Roster([for (var i = 0; i < 3; i++) player(i)])),
      ],
    );
    final phone = phoneOf(tester);
    await phone.use(box, CaseScreen(cases: [c], index: 0, store: CaseStore.memory()), () async {
      await phone.press('مع الجماعة');
      await phone.press('اتّهموا سرّاً');
      await phone.see('who is in');
      await phone.press('يلا نتّهم!');
      for (var i = 0; i < 3; i++) {
        await phone.see('to detective ${i + 1}');
        await phone.press('أنا لاعب ${i + 1}، جاهز!');
        await phone.see('detective ${i + 1}');
        await phone.tap(find.byKey(ValueKey('suspect-${c.suspects[i].id}')));
      }
      await phone.wait(5);
      await phone.seeAll('who was right');
    });
  });

  group('with friends far away', () {
    test('those who don’t pick a face don’t all get the same one', () {
      final got = {for (var i = 0; i < 100; i++) RoomFaces.any()};
      expect(got.length, greaterThan(5));
      expect(got.map(RoomFaces.portrait), everyElement(isNotNull), reason: 'a portrait, not an emoji');
    });

    for (final (what, face) in [('a portrait', RoomFaces.all[9]), ('the last emoji', RoomFaces.all.last), ('the very first', RoomFaces.all.first)]) {
      testWidgets('the row starts at the face from the last time: $what', (tester) async {
        SharedPreferences.setMockInitialValues({});
        await tester.runAsync(OnlineMe('نورة', face).save);
        final phone = Phone(tester, size: const Size(360, 730));
        await phone.use(ProviderContainer(), const OnlineScreen(), () async {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
          await phone.wait(1);
          final check = tester.getRect(find.byIcon(Icons.check_rounded));
          expect(check.left, greaterThan(0));
          expect(check.right, lessThan(360));
          expect(find.byIcon(Icons.check_rounded).hitTestable(), findsOneWidget);
        });
        expect(phone.problems, isEmpty);
      });
    }
  });

  group('on the card that is shared', () {
    Future<Iterable<String>> card(WidgetTester tester, List<Player> winners) async {
      final roster = [...winners, player(3)];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: ResultCard(
              game: GameState(
                settings: const GameSettings(),
                roster: roster,
                teams: const {},
                stats: {for (final p in roster) p.id: PlayerStats(score: winners.contains(p) ? 300 : 100)},
                plan: const [RoundType.trivia],
                roundIndex: 0,
                turnOrder: roster,
                turnIndex: 0,
                phase: GamePhase.finished,
              ),
              date: DateTime(2026, 12, 28),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      return texts(tester);
    }

    testWidgets('a tie shows every winner’s own face', (tester) async {
      for (final n in [1, 2, 3]) {
        final shown = await card(tester, [for (var i = 0; i < n; i++) player(i)]);
        expect(shown.where((t) => kept.any(t.contains)), isEmpty, reason: '$n first');
      }
    });

    testWidgets('a portrait and an emoji share first place, each as they are', (tester) async {
      final shown = await card(tester, [player(0), player(1, portrait: false)]);
      expect(shown.where((t) => t.contains(kept[0])), isEmpty);
      expect(shown.where((t) => t == kept[1]), hasLength(2), reason: 'on top, and in the list');
    });
  });
}

class _Roster extends RosterController {
  _Roster(this.players);
  final List<Player> players;

  @override
  List<Player> build() => players;
}
