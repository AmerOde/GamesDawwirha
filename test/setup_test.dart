import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/widgets/setting_rows.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'phone.dart';

/// The setup of a سهرة: what it offers a group, and what it remembers.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// The setup screen for [players] players, with what the console says.
  Future<void> open(
    WidgetTester tester,
    Future<void> Function(Phone phone, ProviderContainer box) play, {
    required int players,
    Map<String, String> console = const {},
  }) async {
    final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console))]);
    for (var i = 0; i < players; i++) {
      box.read(rosterProvider.notifier).add('لاعب ${i + 1}');
    }
    // Tall enough to have all of it on the screen.
    final phone = Phone(tester, size: const Size(450, 1500));
    await phone.use(box, const SetupScreen(), () => play(phone, box));
    expect(phone.problems, isEmpty);
  }

  testWidgets('two players choosing rounds keep «مين فينا؟» for when a third comes', (tester) async {
    await open(tester, players: 2, (phone, box) async {
      Set<RoundType> kept() => box.read(settingsProvider).rounds;
      expect(find.text(RoundType.whoAmongUs.label), findsNothing);
      await phone.tap(find.text(RoundType.actIt.label));
      expect(kept(), {...GameSettings.allRounds}..remove(RoundType.actIt));
      await phone.tap(find.text('إلغاء'));
      expect(kept(), {RoundType.whoAmongUs, GameSettings.roundsFor(2).first});
      await phone.tap(find.text('الكل'));
      expect(kept(), GameSettings.allRounds);
    });
  });

  testWidgets('what is switched off from afar is not offered, and stays as the group had it', (tester) async {
    const console = {'round_fingers': 'false', 'round_wheel': 'false', 'round_duel': 'false', 'rounds_long': '9'};
    await open(tester, players: 4, console: console, (phone, box) async {
      for (final t in GameSettings.allRounds) {
        expect(find.text(t.label), t == RoundType.fingers ? findsNothing : findsOneWidget);
      }
      expect(tester.widgetList<SwitchRow>(find.byType(SwitchRow)).map((r) => r.title), ['رهان الجولة الأخيرة']);
      expect(find.text('(${GameSettings.allRounds.length - 1} من ${GameSettings.allRounds.length - 1})'), findsOneWidget);
      expect(find.text('9 جولات'), findsOneWidget);

      await phone.tap(find.text(RoundType.proverb.label));
      final s = box.read(settingsProvider);
      expect(s.rounds, {...GameSettings.allRounds}..remove(RoundType.proverb), reason: 'and ✋ is there when it comes back');
      expect((s.wheel, s.duels), (true, true));
    });
  });

  testWidgets('with every round off there is still a سهرة to play', (tester) async {
    await open(tester, players: 3, console: {for (final t in GameSettings.allRounds) t.switchName: 'false'}, (phone, box) async {
      for (final t in GameSettings.allRounds) {
        expect(find.text(t.label), findsOneWidget);
      }
      await phone.press('يلا نبدأ', then: 0);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      await phone.wait(1);
      expect(box.read(gameProvider)?.plan, isNotEmpty);
    });
  });
}
