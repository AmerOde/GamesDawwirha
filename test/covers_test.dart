import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/rounds/registry.dart';
import 'package:majlis/features/setup/round_tiles.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/online/room_state.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:majlis/widgets/lit_picture.dart';
import 'package:majlis/widgets/round_poster.dart';
import 'package:majlis/widgets/show_title.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'phone.dart';

/// The big pictures of the rounds: the poster of the intro, and the tiles of
/// the setup.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every round has its big picture, three wide to two high', () async {
    final covers = {for (final t in RoundType.values) t.spec.cover, for (final r in OnlineRound.values) ?r.cover, GameArt.duelCover};
    for (final path in covers) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: path);
      final picture = await ui.ImageDescriptor.encoded(await ui.ImmutableBuffer.fromUint8List(file.readAsBytesSync()));
      expect(picture.width / picture.height, closeTo(1.5, .01), reason: path);
      expect(picture.width, greaterThanOrEqualTo(1000), reason: '$path has to be sharp on a big screen');
    }
  });

  group('the poster', () {
    /// What the hand feels, and after how many milliseconds.
    late List<(int, String)> felt;
    var now = 0;

    Future<void> open(WidgetTester tester, {bool still = false}) async {
      felt = [];
      now = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') felt.add((now, '${call.arguments}'.split('.').last));
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(400, 800), disableAnimations: still),
            child: const Center(
              child: RoundPoster(title: 'تحدي المعلومات', cover: GameArt.triviaCover, emoji: '🧠'),
            ),
          ),
        ),
      );
    }

    /// How much of [what] can be seen: 0 to 1.
    double seen(WidgetTester tester, Finder what) =>
        [for (final e in find.ancestor(of: what, matching: find.byType(Opacity)).evaluate()) (e.widget as Opacity).opacity].fold(1, (all, one) => all * one);

    testWidgets('hits the wall once, and then its name does: you feel both when you see them', (tester) async {
      await open(tester);
      expect([seen(tester, find.byType(Image)), seen(tester, find.byType(ShowTitle))], [0, 0]);
      while (now < 3000) {
        now += 20;
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect([for (final (_, how) in felt) how], ['heavyImpact', 'mediumImpact']);
      expect(felt.first.$1, closeTo(RoundPoster.lands, 40));
      expect(felt.last.$1, closeTo(RoundPoster.named, 40));
      expect([seen(tester, find.byType(Image)), seen(tester, find.byType(ShowTitle))], [1, 1]);
    });

    testWidgets('is there at once for whoever wants no animations, and nothing bangs', (tester) async {
      await open(tester, still: true);
      expect([seen(tester, find.byType(Image)), seen(tester, find.byType(ShowTitle))], [1, 1]);
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 1)).catchError((_) => 0);
      expect(felt, isEmpty);
    });
  });

  testWidgets('a tile is lit while its round is in, and a tap puts the round in or out', (tester) async {
    final box = ProviderContainer();
    for (final name in ['فهد', 'نورة', 'سعد']) {
      box.read(rosterProvider.notifier).add(name);
    }
    final phone = Phone(tester, size: const Size(400, 1700));
    await phone.use(box, const SetupScreen(), () async {
      Finder tile(RoundType t) => find.descendant(of: find.byType(RoundTiles), matching: find.text(t.label));
      LitPicture picture(RoundType t) => tester.widget(
        find.descendant(
          of: find.ancestor(of: tile(t), matching: find.byType(Stack)).first,
          matching: find.byType(LitPicture),
        ),
      );
      Set<RoundType> chosen() => box.read(settingsProvider).rounds;
      expect(chosen(), GameSettings.allRounds);
      for (final t in GameSettings.allRounds) {
        expect(picture(t).on, isTrue, reason: t.name);
        expect(tester.getSemantics(tile(t)), isSemantics(isButton: true, isSelected: true, hasTapAction: true), reason: t.name);
      }
      await phone.tap(tile(RoundType.actIt));
      expect(chosen(), isNot(contains(RoundType.actIt)));
      expect(picture(RoundType.actIt).on, isFalse);
      expect(tester.getSemantics(tile(RoundType.actIt)), isSemantics(isButton: true, isSelected: false, hasTapAction: true));
      await phone.tap(tile(RoundType.actIt));
      expect(chosen(), contains(RoundType.actIt));
      expect(picture(RoundType.actIt).on, isTrue);
    });
    expect(phone.problems, isEmpty);
  });
}
