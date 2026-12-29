import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/music.dart';
import 'package:majlis/core/sfx.dart';
import 'package:majlis/core/saves.dart';
import 'package:majlis/core/telemetry_firebase.dart';
import 'package:majlis/core/theme.dart';
import 'package:majlis/features/settings/privacy_text.dart';
import 'package:majlis/features/settings/settings_screen.dart';
import 'package:majlis/widgets/game_icon_button.dart';
import 'package:majlis/widgets/setting_rows.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(appName: 'دوّرها', packageName: 'x', version: '1.2.3', buildNumber: '45', buildSignature: '');
    UsageStats.on.value = null;
    Sfx.instance.mutedNotifier.value = false;
    Music.instance.enabled.value = true;
  });

  /// The switch beside [title].
  Finder switchOf(String title) => find.descendant(of: find.byWidgetPredicate((w) => w is SwitchRow && w.title == title), matching: find.byType(GameSwitch));

  /// [size] in dp, with the letters [scale] times as big as the phone's usual.
  Future<void> open(WidgetTester tester, Widget screen, {Size size = const Size(390, 844), double scale = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.build(),
          home: Directionality(textDirection: TextDirection.rtl, child: screen),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  testWidgets('the sound switch turns the sounds off and on, and it is remembered', (tester) async {
    await open(tester, const SettingsScreen());
    await tester.tap(switchOf('أصوات اللعبة'));
    await tester.pump();
    expect(Sfx.instance.mutedNotifier.value, isTrue);
    expect((await SharedPreferences.getInstance()).getKeys(), isNotEmpty);
    await tester.tap(switchOf('أصوات اللعبة'));
    await tester.pump();
    expect(Sfx.instance.mutedNotifier.value, isFalse);
  });

  testWidgets('the music has its own switch, which waits while all the sounds are off', (tester) async {
    await open(tester, const SettingsScreen());
    bool isOn() => tester.widget<GameSwitch>(switchOf('الموسيقى')).value;
    expect(isOn(), isTrue);
    await tester.tap(switchOf('الموسيقى'));
    await tester.pump();
    expect((isOn(), Music.instance.enabled.value, Sfx.instance.mutedNotifier.value), (false, false, false));
    expect((await SharedPreferences.getInstance()).getBool(Save.music.key), isFalse);
    await tester.tap(switchOf('الموسيقى'));
    await tester.pump();
    expect(isOn(), isTrue);

    await tester.tap(switchOf('أصوات اللعبة'));
    await tester.pump();
    expect((isOn(), tester.widget<GameSwitch>(switchOf('الموسيقى')).enabled), (false, false));
    expect(Music.instance.enabled.value, isTrue, reason: 'what was chosen stays for when the sounds are back');
  });

  testWidgets('the reports switch is there only where reports are sent', (tester) async {
    await open(tester, const SettingsScreen());
    expect(find.text('إحصائيات وتقارير أعطال'), findsNothing);
    UsageStats.on.value = false;
    await tester.pump();
    expect(find.text('إحصائيات وتقارير أعطال'), findsOneWidget);
    expect(tester.widget<GameSwitch>(switchOf('إحصائيات وتقارير أعطال')).value, isFalse);
  });

  testWidgets('«راسلنا» copies the address', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await open(tester, const SettingsScreen());
    await tester.tap(find.text('راسلنا'));
    await tester.pump();
    expect(copied, contactEmail);
    expect(find.text('انتسخ البريد'), findsOneWidget);
  });

  testWidgets('the way back is read out by itself, not in one with the title', (tester) async {
    final reading = tester.ensureSemantics();
    await open(tester, const SettingsScreen());
    await settle(tester);
    final back = tester.getSemantics(find.byType(GameIconButton));
    expect(back, isSemantics(isButton: true, isEnabled: true, hasTapAction: true, tooltip: 'رجوع', label: ''));
    reading.dispose();
  });

  testWidgets('the version is at the bottom', (tester) async {
    await open(tester, const SettingsScreen());
    expect(find.textContaining('1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('the policy opens inside the app, whole, even on a small phone with big letters', (tester) async {
    await open(tester, const SettingsScreen(), size: const Size(320, 568), scale: 1.4);
    UsageStats.on.value = true;
    await tester.pump();
    await tester.scrollUntilVisible(find.text('سياسة الخصوصية'), 80, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(find.text('سياسة الخصوصية'));
    await settle(tester);
    expect(find.text(privacyIntro), findsOneWidget);
    for (final (title, lines) in privacySections) {
      for (final l in [title, for (final l in lines) l.startsWith('• ') ? l.substring(2) : l]) {
        await tester.scrollUntilVisible(find.text(l), 120, scrollable: find.byType(Scrollable).first, maxScrolls: 200);
      }
    }
  });

  testWidgets('the fonts bring their licenses along', (tester) async {
    for (final font in ['Lalezar', 'Tajawal', 'Emoji']) {
      expect(await rootBundle.loadString('assets/fonts/OFL-$font.txt'), contains('SIL OPEN FONT LICENSE'));
    }
  });
}
