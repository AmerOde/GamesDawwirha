import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/remote.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/harbouq/friends/challenge_code.dart';
import 'package:majlis/harbouq/friends/friends_screen.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/screens/play_screen.dart';
import 'package:majlis/harbouq/screens/world_screen.dart';
import 'package:majlis/harbouq/widgets/evidence_board.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';
import 'package:majlis/widgets/cover_tile.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'online_helpers.dart' hide wire;
import 'phone.dart';

/// What the console switched off, in عالم حربوق and in the online rooms. The
/// home screen has home_test.dart, and the setup of a سهرة setup_test.dart.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, Widget home, Map<String, String> console, Future<void> Function(Phone phone, ProviderContainer box) play) async {
    final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console))]);
    final phone = Phone(tester, size: const Size(450, 1900));
    await phone.use(box, home, () => play(phone, box));
    expect(phone.problems, isEmpty);
  }

  group('عالم حربوق', () {
    const played = {'harbouq_v2': '{"xp":40,"levels":{"liar":{"endless":{"s":1,"b":900,"p":3,"m":7}}},"name":"سارة","pid":"me1","told":["rules_safe"]}'};
    Finder photo(HarbouqGame g) => find.ancestor(of: find.text(g.title), matching: find.byType(PinnedPhoto));

    testWidgets('a game that is off is locked, and what was won in it stays', (tester) async {
      SharedPreferences.setMockInitialValues(played);
      await open(tester, const HarbouqWorldScreen(), {'game_liar': 'false'}, (phone, _) async {
        expect(find.descendant(of: photo(HarbouqGame.liar), matching: find.text('راجعة قريب')), findsOneWidget);
        expect(find.descendant(of: photo(HarbouqGame.liar), matching: find.text('رقمك 7')), findsOneWidget);
        expect(find.text('راجعة قريب'), findsOneWidget);
        await phone.tap(find.text(HarbouqGame.liar.title));
        expect(find.byType(HarbouqPlayScreen), findsNothing);
        expect(find.textContaining('راجعة قريب! نجومك محفوظة'), findsOneWidget);
        await phone.tap(find.text(HarbouqGame.safe.title));
        expect(find.byType(HarbouqPlayScreen), findsOneWidget);
      });
      await open(tester, const HarbouqWorldScreen(), const {}, (phone, _) async {
        expect(find.text('راجعة قريب'), findsNothing);
        await phone.tap(find.text(HarbouqGame.liar.title));
        expect(find.byType(HarbouqPlayScreen), findsOneWidget);
      });
    });

    testWidgets('the road, the run through all the games and the cases can be off as well', (tester) async {
      SharedPreferences.setMockInitialValues(played);
      await open(tester, const HarbouqWorldScreen(), {'game_road': 'false', 'game_genius': 'false', 'game_mystery': 'false'}, (phone, _) async {
        // The files of the road are read from the disk.
        for (var i = 0; i < 40 && find.text('الخريطة').evaluate().isEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await phone.wait(.5);
        }
        for (final there in [
          phone.button((l) => l == 'ابدأ الرحلة'),
          find.text('الخريطة'),
          find.text(HarbouqGame.genius.title),
          find.text(HarbouqGame.mystery.title),
        ]) {
          await phone.tap(there);
          expect(find.byType(HarbouqWorldScreen), findsOneWidget);
          expect(find.textContaining('راجعة قريب! نجومك محفوظة'), findsOneWidget);
        }
      });
    });

    testWidgets('its daily challenge alone can be off', (tester) async {
      await open(tester, const HarbouqWorldScreen(), {'play_harbouq_daily': 'false'}, (phone, _) async {
        expect(find.text('تحدي اليوم'), findsNothing);
        expect(find.text('الأصدقاء'), findsOneWidget);
        expect(find.text('تحدي الداهية'), findsOneWidget);
      });
    });

    testWidgets('a friend’s challenge in a game that is off is for later', (tester) async {
      SharedPreferences.setMockInitialValues(played);
      final code = ChallengeCode(gameId: HarbouqGame.liar.id, level: 's7788', score: 300, solved: 2, name: 'علي', playerId: 'ali');
      Future<void> paste(Phone phone) async {
        await phone.press('عندي تحدي من صاحبي');
        await tester.enterText(find.byType(TextField), code.encode());
        await phone.wait(1);
        await phone.tap(find.text('افتح'));
      }

      await open(tester, const HarbouqFriendsScreen(), {'game_liar': 'false'}, (phone, _) async {
        await paste(phone);
        expect(find.textContaining('خلّ الرسالة عندك'), findsOneWidget);
        expect(find.byType(HarbouqPlayScreen), findsNothing);
      });
      await open(tester, const HarbouqFriendsScreen(), const {}, (phone, _) async {
        await paste(phone);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await phone.wait(1);
        expect(find.textContaining('خلّ الرسالة عندك'), findsNothing);
        expect(find.byType(Dialog), findsOneWidget, reason: 'it was not used up');
      });
    });

    testWidgets('the friends screen says what a duel pays now', (tester) async {
      await open(tester, const HarbouqFriendsScreen(), {'xp_duel': '12', 'xp_duel_win': '34'}, (phone, _) async {
        expect(find.textContaining('+12 XP'), findsOneWidget);
        expect(find.textContaining('+34 XP'), findsOneWidget);
      });
    });
  });

  group('online', () {
    test('a round goes by the same switch as on one phone; something always stays', () {
      List<OnlineRound> offered(Iterable<String> off) => OnlineRound.offered(Remote.read({for (final s in off) s: 'false'}));
      expect(offered(const []), OnlineRound.values);
      expect(offered(['round_actIt', 'game_mystery']), [OnlineRound.trivia, OnlineRound.who, OnlineRound.proverb]);
      expect(offered([for (final r in OnlineRound.values) r.switchName]), OnlineRound.values);
      expect({for (final r in OnlineRound.values) r.switchName}, {'round_trivia', 'round_whoAmongUs', 'round_proverb', 'round_actIt', 'game_mystery'});
    });

    testWidgets('the host picks from what is on, and the game has only that', (tester) async {
      final rooms = TestRooms();
      late RoomHost h;
      await tester.runAsync(() async {
        h = await RoomHost.open(rooms, host, content());
        await rooms.send(h.code, 'p1', {'type': 'join', 'name': 'علي', 'emoji': '😎'});
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await open(tester, RoomScreen(client: h.seat, host: h, cases: cases), {'round_actIt': 'false', 'game_mystery': 'false'}, (phone, _) async {
        final tiles = tester.widgetList<CoverTile>(find.byType(CoverTile));
        expect(tiles.map((t) => t.label), [for (final r in OnlineRound.values.take(3)) r.label]);
        expect(tiles.map((t) => t.on), everyElement(isTrue));
        await phone.tap(find.text(OnlineRound.who.label));
        await phone.press('يلا نبدأ!');
        expect(h.engine.state.plan, [OnlineRound.trivia, OnlineRound.proverb]);
      });
    });

    testWidgets('the way in shows the rounds there are', (tester) async {
      await open(tester, const OnlineScreen(), {'round_proverb': 'false'}, (phone, _) async {
        final shown = find.descendant(of: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_WhatIsPlayed'), matching: find.byType(GameIcon));
        expect(tester.widgetList<GameIcon>(shown).map((i) => i.emoji), ['🧠', '🤭', '🎭', '🕵️']);
      });
    });
  });
}
