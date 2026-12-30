import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/firebase_start.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/daily/daily_screen.dart';
import 'package:majlis/features/home/home_notices.dart';
import 'package:majlis/features/home/home_screen.dart';
import 'package:majlis/features/home/home_stage.dart';
import 'package:majlis/features/host/host_lines.dart';
import 'package:majlis/features/host/salloum.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/harbouq/screens/world_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'party_helpers.dart';
import 'phone.dart';

/// The home screen when the console has something to say.
void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirebaseStart.enabled = true;
  });
  tearDown(() => FirebaseStart.enabled = false);

  const start = 'ابدأ السهرة', online = 'أصحابك بعيدين؟ العبوا عن بعد', daily = 'لغز اليوم', world = 'عالم حربوق', solo = 'تحدّى سلّوم';

  /// A moment some time from now, as the console has it.
  String after(Duration d) => clock.now().add(d).toUtc().toIso8601String();

  Map<String, String> event({Duration from = Duration.zero, Duration to = const Duration(days: 3), String? pack, int xp = 1}) => {
    'event': jsonEncode({'title': 'رمضان مبارك', 'emoji': '🌙', 'line': 'سهرات كل ليلة', 'from': after(from), 'to': after(to), 'pack': ?pack, 'xp': xp}),
  };
  Map<String, String> closed({Duration from = Duration.zero, Duration to = const Duration(hours: 2)}) => {
    'maintenance': jsonEncode({'line': 'نرتّب المجلس ونرجع لكم', 'from': after(from), 'to': after(to)}),
  };

  Future<void> open(
    WidgetTester tester,
    Map<String, String> console,
    Future<void> Function(Phone phone, ProviderContainer box) play, {
    bool atOnce = false,
  }) async {
    final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console))]);
    final phone = Phone(tester);
    await phone.use(box, const HomeScreen(), () => play(phone, box), atOnce: atOnce);
    expect(phone.problems, isEmpty);
  }

  testWidgets('has everything as built, and only what is on when the console says so', (tester) async {
    for (final (off, gone) in [
      (<String>[], <String>[]),
      (['play_online'], [online]),
      (['play_daily'], [daily]),
      (['play_harbouq'], [world]),
      (['play_solo'], [solo]),
      (['play_online', 'play_daily', 'play_harbouq', 'play_solo'], [online, daily, world, solo]),
    ]) {
      await open(tester, {for (final s in off) s: 'false'}, (phone, _) async {
        for (final text in [start, online, daily, world, solo]) {
          expect(find.text(text), gone.contains(text) ? findsNothing : findsOneWidget, reason: '$text without $off');
        }
      });
    }
  });

  group('the entrance', () {
    final buttons = [start, online, daily, world, solo].map(find.text), bubble = find.byType(SpeechBubble);

    /// How much of [f] can be seen: from 0 to 1.
    double seen(WidgetTester tester, Finder f) =>
        tester.widgetList<Opacity>(find.ancestor(of: f, matching: find.byType(Opacity))).fold(1, (all, o) => all * o.opacity);

    testWidgets('brings everything on when the app starts, and only then', (tester) async {
      await open(tester, {}, atOnce: true, (phone, _) async {
        expect(buttons.map((b) => seen(tester, b)), everyElement(0));
        expect(bubble, findsNothing);
        await phone.wait(3);
        expect(buttons.map((b) => seen(tester, b)), everyElement(1));
        expect(bubble, findsOneWidget);
        await phone.tap(find.text(start));
        expect(find.byType(PlayersScreen), findsOneWidget);
        await tester.binding.handlePopRoute();
        await phone.wait(1);
        expect(find.byType(PlayersScreen), findsNothing);
        expect(buttons.map((b) => seen(tester, b)), everyElement(1));
      });
    });

    testWidgets('is left out for whoever has turned the animations off', (tester) async {
      noAnimations(tester);
      await open(tester, {}, atOnce: true, (phone, _) async {
        expect(buttons.map((b) => seen(tester, b)), everyElement(1));
        expect(bubble, findsOneWidget);
      });
    });
  });

  testWidgets('سلّوم has something else to say every time he is touched', (tester) async {
    await open(tester, {}, (phone, _) async {
      await phone.wait(1);
      String said() => tester.widget<SpeechBubble>(find.byType(SpeechBubble)).text;
      for (var i = 0; i < 5; i++) {
        final before = said();
        await tester.tapAt(tester.getCenter(find.byType(HomeStage)));
        await phone.wait(1);
        expect(said(), isNot(before));
        expect(HostLines.greeting, contains(said()));
      }
    });
  });

  testWidgets('an event opens the players with its pack', (tester) async {
    await open(tester, event(pack: 'youth'), (phone, box) async {
      expect(find.textContaining('XP'), findsNothing);
      // The packs come from the disk.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await phone.tap(find.text('رمضان مبارك'));
      expect(find.byType(PlayersScreen), findsOneWidget);
      expect(box.read(settingsProvider).pack, 'youth');
    });
  });

  testWidgets('an event with a pack this phone doesn’t have leaves the group its own', (tester) async {
    await open(tester, event(pack: 'moon'), (phone, box) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await phone.tap(find.text('رمضان مبارك'));
      expect(find.byType(PlayersScreen), findsOneWidget);
      expect(box.read(settingsProvider).pack, 'base');
    });
  });

  testWidgets('an event about XP leads to عالم حربوق, unless that is off', (tester) async {
    await open(tester, event(xp: 2), (phone, _) async {
      expect(find.textContaining('×2'), findsOneWidget);
      await phone.tap(find.text('رمضان مبارك'));
      expect(find.byType(HarbouqWorldScreen), findsOneWidget);
      expect(find.textContaining('الخبرة ×2'), findsOneWidget);
    });
    await open(tester, {...event(xp: 2), 'play_harbouq': 'false'}, (phone, _) async {
      await phone.tap(find.text('رمضان مبارك'));
      expect(find.text(start), findsOneWidget, reason: 'nowhere to go');
    });
  });

  testWidgets('an event comes and goes while the screen is open', (tester) async {
    await open(tester, event(from: const Duration(minutes: 1), to: const Duration(minutes: 3)), (phone, _) async {
      expect(find.byType(EventCard), findsNothing);
      await phone.wait(60);
      expect(find.byType(EventCard), findsOneWidget);
      await phone.wait(120);
      expect(find.byType(EventCard), findsNothing);
    });
  });

  testWidgets('a closed game says when it is back, and opens by itself', (tester) async {
    await open(tester, closed(), (phone, _) async {
      expect(find.textContaining('نرتّب المجلس'), findsOneWidget);
      expect(find.textContaining('نرجع لكم الساعة'), findsWidgets);
      for (final text in [start, online, daily, world, solo]) {
        expect(find.text(text), findsNothing);
      }
      await phone.tap(find.byTooltip('الإعدادات والخصوصية'));
      expect(find.text('سياسة الخصوصية'), findsOneWidget, reason: 'that stays open');
      await tester.binding.handlePopRoute();
      await phone.wait(1);
      await tester.pump(const Duration(hours: 2));
      await phone.wait(2);
      expect(find.text(start), findsOneWidget);
    });
  });

  testWidgets('nobody is thrown out of a game when it closes', (tester) async {
    await open(tester, closed(from: const Duration(minutes: 1)), (phone, _) async {
      await phone.tap(find.text(daily));
      expect(find.byType(DailyScreen), findsOneWidget);
      await phone.wait(70);
      expect(find.byType(DailyScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await phone.wait(1);
      expect(find.byType(ClosedNotice), findsOneWidget);
    });
  });

  group('a version too old to go on', () {
    final opened = <String>[];
    setUp(() {
      opened.clear();
      PackageInfo.setMockInitialValues(appName: 'دوّرها', packageName: 'com.example.dawwirha', version: '1.0.0', buildNumber: '1', buildSignature: '');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), (
        call,
      ) async {
        if (call.method == 'launch') opened.add((call.arguments as Map)['url'] as String);
        return true;
      });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/url_launcher'), null);
    });

    testWidgets('gets a button to its page in the store', (tester) async {
      await open(tester, {'min_version': '99'}, (phone, _) async {
        expect(find.text(start), findsNothing);
        await phone.press('حدّث اللعبة');
        expect(opened, ['https://play.google.com/store/apps/details?id=com.example.dawwirha']);
      });
    });

    testWidgets('or to the link the console has', (tester) async {
      await open(tester, {'min_version': '99', 'update_link': 'https://example.com/get'}, (phone, _) async {
        await phone.press('حدّث اللعبة');
        expect(opened, ['https://example.com/get']);
      });
    });

    testWidgets('and on an iPhone without a link, only the words', variant: TargetPlatformVariant.only(TargetPlatform.iOS), (tester) async {
      await open(tester, {'min_version': '99'}, (phone, _) async {
        expect(find.textContaining('App Store'), findsOneWidget);
        expect(phone.button((l) => l == 'حدّث اللعبة'), findsNothing);
      });
    });
  });
}
