import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/cases/cases_screen.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/daily/daily_screen.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/friends/challenge_code.dart';
import 'package:majlis/harbouq/friends/friends_screen.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/road/notebook_screen.dart';
import 'package:majlis/harbouq/road/road.dart';
import 'package:majlis/harbouq/road/road_screen.dart';
import 'package:majlis/harbouq/road/story_screen.dart';
import 'package:majlis/harbouq/screens/play_screen.dart';
import 'package:majlis/harbouq/screens/world_screen.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/online_setup.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/widgets/load_failed.dart';

import 'content_helpers.dart';
import 'fonts.dart';
import 'online_helpers.dart';

/// The app's files over a connection that is down at first.
class Flaky extends CachingAssetBundle {
  bool down = true;

  @override
  Future<ByteData> load(String key) async {
    if (down) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(Uint8List.fromList(File(key).readAsBytesSync()));
  }
}

/// Fails the first time it is asked, then gives [value].
Future<T> Function() secondTry<T>(T value, {int fails = 1}) {
  var tries = 0;
  return () async => tries++ < fails ? throw StateError('HTTP 503 https://example.com/x.json') : value;
}

void main() {
  late Road road;
  late Pools pools;
  setUpAll(() async {
    await loadAppFonts();
    road = await Road.load(Files());
    pools = await Pools.load(Files());
  });

  test('another try loads for real, not the failure the bundle remembers', () async {
    final files = Flaky();
    for (final load in <Future<Object> Function()>[
      () => QuestionBank.loadBundled(files),
      () => loadDailyPuzzles(files),
      () => loadCases(files),
      () => Road.load(files),
      () => Pools.load(files),
    ]) {
      files.down = true;
      await expectLater(load(), throwsA(isA<FlutterError>()));
      files.down = false;
      await expectLater(load(), completes);
    }
  });

  final puzzles = [
    for (final j in ((jsonDecode(File('assets/content/daily_base.json').readAsStringSync()) as Map)['items'] as List))
      DailyPuzzle.fromJson(j as Map<String, dynamic>),
  ];

  late TestRooms rooms;

  /// Shows [screen] with a load that fails once; with [noPacks], that is the
  /// packs' cards instead of the questions.
  Future<void> open(WidgetTester tester, Widget screen, {bool noPacks = false, int fails = 1, double high = 640}) async {
    rooms = TestRooms();
    final daily = secondTry(puzzles),
        files = secondTry(cases),
        stops = secondTry(road),
        written = secondTry(pools),
        questions = secondTry(bank, fails: fails),
        packs = secondTry(packCards);
    await tester.binding.setSurfaceSize(Size(360, high));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dailyPuzzlesProvider.overrideWith((_) => daily()),
          dailyStoreProvider.overrideWith((_) async => DailyStore.memory()),
          casesProvider.overrideWith((_) => files()),
          caseStoreProvider.overrideWith((_) async => CaseStore.memory()),
          roadProvider.overrideWith((_) => stops()),
          poolsProvider.overrideWith((_) => written()),
          harbouqStoreProvider.overrideWith((_) async => HarbouqStore.memory()),
          if (noPacks) ...[
            packCardsProvider.overrideWith((_) => packs()),
            questionBankProvider.overrideWith((ref) => ref.watch(packCardsProvider.future).then((_) => bank)),
          ] else
            questionBankProvider.overrideWith((_) => questions()),
          seenStoreProvider.overrideWith((_) async => SeenStore.memory()),
          onlineProvider.overrideWith((_) async => OnlineConnection(rooms, 'me')),
        ],
        child: MaterialApp(
          home: Directionality(textDirection: TextDirection.rtl, child: screen),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  }

  for (final (name, screen, content) in [
    ('the daily puzzle', const DailyScreen(), find.byType(DailyBoard)),
    ('the cases', const CasesScreen(), find.byKey(ValueKey('case-${cases.first.id}'))),
    ('the road', const RoadScreen(), find.text('ليلة المجلس')),
    ('the notebook', const NotebookScreen(), find.byType(ThiefNote)),
    ('عالم حربوق itself', const HarbouqWorldScreen(), find.text('ابدأ الرحلة')),
    ('a stop', const HarbouqPlayScreen.road('majlis_1'), find.text('يلا نبدأ')),
    ('a run', const HarbouqPlayScreen.run(HarbouqGame.cipher), find.text('يلا نبدأ')),
    ('the challenge of the day', const HarbouqPlayScreen.daily(daily: 20270208), find.text('يلا نبدأ')),
  ]) {
    testWidgets('$name: says it in words, with another try and a way back', (tester) async {
      await open(tester, screen);
      expect(find.textContaining('503'), findsNothing);
      expect(find.textContaining('جرّب مرة ثانية'), findsNWidgets(2));
      expect(find.byTooltip('رجوع'), findsOneWidget);
      expect(content, findsNothing);
      await tester.tap(find.text('جرّب مرة ثانية'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(content, findsWidgets);
      await close(tester);
    });
  }

  testWidgets('a friend’s challenge whose stop did not load can be opened again', (tester) async {
    Future<void> paste() async {
      await tester.tap(find.text('عندي تحدي من صاحبي'));
      await tester.pump(const Duration(seconds: 1));
      final code = ChallengeCode(gameId: HarbouqGame.road.id, level: 'majlis_2', score: 420, name: 'Sara', playerId: 'q1');
      await tester.enterText(find.byType(TextField), code.encode());
      await tester.tap(find.text('افتح'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }

    await open(tester, const HarbouqFriendsScreen());
    await paste();
    expect(find.text(LoadFailed.line), findsWidgets);
    expect(find.text('قبلت التحدي!'), findsNothing);
    await paste();
    expect(find.text('قبلت التحدي!'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a stop that is not in this version says so instead of breaking', (tester) async {
    await open(tester, const HarbouqPlayScreen.road('souq'));
    await tester.tap(find.text('جرّب مرة ثانية'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoadFailed), findsOneWidget);
    await close(tester);
  });

  /// Where a سهرة is set up, and the button that starts it.
  Future<void> setUpThree(WidgetTester tester, {required int fails}) async {
    // High enough for the packs, which come last.
    await open(tester, const SetupScreen(), fails: fails, high: 1600);
    expect(find.textContaining(packCards.first.name), findsOneWidget);
    final box = ProviderScope.containerOf(tester.element(find.byType(SetupScreen)));
    box.read(rosterProvider.notifier)
      ..add('Ali')
      ..add('Sara')
      ..add('Omar');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('questions that did not load while a سهرة was set up are asked for again when it starts', (tester) async {
    await setUpThree(tester, fails: 1);
    expect(find.byType(GameScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a سهرة whose questions did not load can be started again', (tester) async {
    await setUpThree(tester, fails: 2);
    expect(find.textContaining('ما قدرت أجهّز الأسئلة'), findsWidgets);
    expect(find.byType(GameScreen), findsNothing);
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(GameScreen), findsOneWidget);
    await close(tester);
  });

  for (final noPacks in [false, true]) {
    testWidgets('an online room whose ${noPacks ? 'packs' : 'questions'} did not load can be opened again', (tester) async {
      await open(tester, const OnlineScreen(), noPacks: noPacks);
      await tester.enterText(find.byType(TextField).first, 'Ali');
      Future<void> tryIt() async {
        await tester.tap(find.text('افتح غرفة'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await tryIt();
      expect(find.textContaining('ما قدرنا نتصل'), findsOneWidget);
      expect(find.byType(RoomScreen), findsNothing);
      await tryIt();
      expect(find.byType(RoomScreen), findsOneWidget);
      await close(tester);
    });
  }

  testWidgets('the packs whose cards did not load are there after another try', (tester) async {
    await open(tester, const SetupScreen(), noPacks: true, high: 1600);
    expect(find.textContaining(packCards.first.name), findsNothing);
    await tester.tap(find.text('يلا نبدأ'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('ما قدرت أجهّز الأسئلة'), findsWidgets);
    expect(find.textContaining(packCards.first.name), findsOneWidget);
    await close(tester);
  });

  testWidgets('✋ is left out on an iPhone with more than five players, and the screen says so', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view
      ..physicalSize = const Size(390, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, const SetupScreen());
    await tester.binding.setSurfaceSize(const Size(390, 2000));
    final box = ProviderScope.containerOf(tester.element(find.byType(SetupScreen)));
    final roster = box.read(rosterProvider.notifier);
    for (final n in ['A', 'B', 'C', 'D', 'E']) {
      roster.add(n);
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('حطّ إصبعك'), findsOneWidget);
    roster.add('F');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('حطّ إصبعك'), findsNothing);
    expect(find.textContaining('على الآيفون لين 5 لاعبين'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
    await close(tester);
  });
}
