import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/cases/case_screen.dart';
import 'package:majlis/cases/cases_screen.dart';
import 'package:majlis/content/content_file.dart';
import 'package:majlis/core/firebase_start.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/daily/daily_screen.dart';
import 'package:majlis/features/game/game_screen.dart';
import 'package:majlis/features/home/home_screen.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/harbouq/engine/content.dart';
import 'package:majlis/harbouq/engine/achievements.dart';
import 'package:majlis/harbouq/engine/game_spec.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/friends/challenge_code.dart';
import 'package:majlis/harbouq/friends/friends_screen.dart';
import 'package:majlis/harbouq/games/witness.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/road/accuse_screen.dart';
import 'package:majlis/harbouq/road/notebook_screen.dart';
import 'package:majlis/harbouq/road/road.dart';
import 'package:majlis/harbouq/road/road_screen.dart';
import 'package:majlis/harbouq/road/story_screen.dart';
import 'package:majlis/harbouq/screens/achievements_screen.dart';
import 'package:majlis/harbouq/screens/play_screen.dart';
import 'package:majlis/harbouq/screens/result_screen.dart';
import 'package:majlis/harbouq/screens/world_screen.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/room_engine.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/online/room_session.dart';
import 'package:majlis/online/room_state.dart';
import 'package:majlis/widgets/flip_card.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_helpers.dart';
import 'fonts.dart';
import 'long_texts.dart';
import 'online_helpers.dart' show TestRooms;
import 'phone.dart';

/// Every screen outside a سهرة on small phones and with big letters: all the
/// cases, puzzles and levels, and the longest names a group can have. The
/// سهرة itself is in small_phone_test.dart.
void main() {
  late Road road;
  late Pools pools;
  setUpAll(() async {
    await loadAppFonts();
    road = await longestRoad();
    pools = await Pools.load(Files());
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirebaseStart.enabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/share'),
      (_) async => 'ok',
    );
  });
  tearDown(() => FirebaseStart.enabled = false);

  final cases = [
    for (final j in contentFile('cases_base.json').json.objects('items')) CaseFile.fromJson(j),
    CaseFile.fromJson(stretched(contentFile('cases_base.json').json.objects('items').last, 'cases')..['id'] = 'long'),
  ];
  // The first days get the longest texts a puzzle may have.
  final puzzles = [
    for (final (day, j) in contentFile('daily_base.json').json.objects('items').indexed) DailyPuzzle.fromJson(day < 4 ? stretched(j, 'daily') : j),
  ];

  for (final (what, size, bars, letters) in const [
    ('a phone with just enough room', Size(360, 778), EdgeInsets.symmetric(vertical: 24), 1.0),
    ('an old small phone', Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), 1.0),
    ('a phone with big letters', Size(360, 778), EdgeInsets.symmetric(vertical: 24), 1.3),
  ]) {
    group('on $what', () {
      /// Opens [home] and goes through it with [play].
      /// What was wrong is known at once, or, with [into], of all of them at the end.
      Future<void> check(
        WidgetTester tester,
        String name,
        Widget home,
        Future<void> Function(Phone phone) play, {
        ProviderContainer? box,
        List<String>? into,
      }) async {
        final phone = Phone(tester, size: size, bars: bars, letters: letters, name: '${size.height.round()}-$letters-$name');
        await phone.use(box ?? ProviderContainer(), home, () => play(phone));
        into == null ? expect(phone.problems, isEmpty) : into.addAll(phone.problems);
      }

      testWidgets('home and settings', (tester) async {
        SharedPreferences.setMockInitialValues({'harbouq_v2': _veteran});
        await check(tester, 'home', const HomeScreen(), (phone) async {
          await phone.see('home');
          await phone.tap(find.byTooltip('الإعدادات والخصوصية'));
          await phone.seeAll('settings');
          await phone.tap(find.text('سياسة الخصوصية'));
          await phone.seeAll('privacy');
        });
      });

      testWidgets('home, when the console has something to say', (tester) async {
        SharedPreferences.setMockInitialValues({'harbouq_v2': _veteran});
        PackageInfo.setMockInitialValues(appName: '', packageName: 'x', version: '1.0.0', buildNumber: '1', buildSignature: '');
        String at(int days) => DateTime.now().add(Duration(days: days)).toUtc().toIso8601String();
        // As long as the guide says these texts can be.
        final said = {'emoji': '🌙', 'from': at(-1), 'to': at(1)};
        for (final (what, console) in [
          (
            'event',
            {
              'event': jsonEncode({...said, 'title': 'عيد الفطر المبارك', 'line': 'باقة العيد نزلت، وخبرة مضاعفة لين الأحد', 'pack': 'base', 'xp': 3}),
            },
          ),
          (
            'closed',
            {
              'maintenance': jsonEncode({...said, 'line': 'نرتّب المجلس شوي ونرجع لكم بأسئلة جديدة… القهوة علينا'}),
            },
          ),
          ('too old', {'min_version': '99'}),
          ('one card', {'play_daily': 'false', 'play_online': 'false'}),
        ]) {
          final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console))]);
          await check(tester, 'home-$what', const HomeScreen(), box: box, (phone) => phone.see('home, $what'));
        }
        final box = ProviderContainer(
          overrides: [
            remoteStoreProvider.overrideWithValue(
              RemoteStore.memory()..keep({for (final g in HarbouqGame.values) g.switchName: 'false', 'play_harbouq_daily': 'false'}),
            ),
          ],
        );
        await check(tester, 'world-off', const HarbouqWorldScreen(), box: box, (phone) => phone.seeAll('world, all off'));
      });

      testWidgets('the players and the setup', (tester) async {
        final box = ProviderContainer();
        await check(tester, 'players', const PlayersScreen(), box: box, (phone) async {
          await phone.see('nobody yet');
          tester.view.viewInsets = const FakeViewPadding(bottom: 290);
          await phone.wait(1);
          await phone.see('typing');
          for (final (i, name) in longNames.indexed) {
            await tester.enterText(find.byType(TextField), name);
            await phone.tap(find.byIcon(Icons.add_rounded));
            if (i < 3) await phone.see('typing, ${i + 1} in');
          }
          expect(box.read(rosterProvider), hasLength(longNames.length));
          tester.view.viewInsets = FakeViewPadding.zero;
          await phone.wait(1);
          await phone.seeAll('all in');
          await phone.tap(find.byTooltip('امسح الكل'));
          await phone.see('all out');
          await phone.tap(find.text('رجّع الأسماء'));
          await phone.tap(find.byIcon(Icons.edit_rounded).first);
          await phone.seeAll('choosing a face');
          await phone.tap(find.text(playerEmojis.first));
          await phone.press('التالي');
          await phone.seeAll('setup');
          box.read(settingsProvider.notifier).update((s) => s.copyWith(mode: GameMode.teams));
          await phone.wait(1);
          await phone.seeAll('setup, teams');
        });
      });

      testWidgets('leaving a سهرة, and coming back to it', (tester) async {
        final box = ProviderContainer();
        box
            .read(gameProvider.notifier)
            .start(
              roster: [for (var i = 0; i < 3; i++) Player(id: i, name: longNames[i], emoji: playerEmojis[i], color: playerColors[i])],
              settings: const GameSettings(rounds: {RoundType.trivia}, length: GameLength.short),
              teams: const {},
              bank: longestBank(),
            );
        await check(tester, 'leaving', const GameScreen(), box: box, (phone) async {
          await tester.binding.handlePopRoute();
          await phone.wait(1);
          await phone.see('leave?');
          await phone.tap(find.text('لا، نكمّل'));
          await phone.press('يلا!');
          await phone.tap(phone.button((l) => l.startsWith('أنا ')));
          await phone.tap(find.byType(FlipCard), then: 2);
          for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
            tester.binding.handleAppLifecycleStateChanged(s);
          }
          for (final s in const [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
            tester.binding.handleAppLifecycleStateChanged(s);
          }
          await phone.wait(1);
          await phone.see('back from a call');
        });
      });

      testWidgets('the cases', (tester) async {
        final store = CaseStore.memory();
        for (final (i, c) in cases.indexed) {
          await check(tester, 'case-${i + 1}', CaseScreen(cases: cases, index: i, store: store), (phone) async {
            await phone.seeAll('case ${c.id}');
            await phone.press('ألعبها لحالي');
            await phone.seeAll('case ${c.id} clues');
            await phone.tap(find.text('تلميح'));
            await phone.see('case ${c.id} hint');
            await phone.press('اتّهم');
            await phone.tap(find.byKey(ValueKey('suspect-${c.suspects.firstWhere((s) => s.id != c.culprit).id}')));
            await phone.see('case ${c.id} not them');
            await phone.tap(find.byKey(ValueKey('suspect-${c.culprit}')), then: 3);
            await phone.seeAll('case ${c.id} solved');
          });
        }
        await check(
          tester,
          'cases',
          const CasesScreen(),
          box: ProviderContainer(overrides: [casesProvider.overrideWith((_) => cases), caseStoreProvider.overrideWith((_) => store)]),
          (phone) => phone.seeAll('all the cases'),
        );
      });

      testWidgets('a case with a group', (tester) async {
        for (final known in [false, true]) {
          final box = ProviderContainer();
          await check(tester, 'group-$known', CaseScreen(cases: cases, index: 0, store: CaseStore.memory()), box: box, (phone) async {
            for (final name in [if (known) ...longNames]) {
              box.read(rosterProvider.notifier).add(name);
            }
            await phone.press('مع الجماعة');
            await phone.press('اتّهموا سرّاً');
            await phone.see('who is in');
            await phone.press('يلا نتّهم!');
            for (var i = 0; i < (known ? longNames.length : 4); i++) {
              await phone.see('to detective ${i + 1}');
              await phone.tap(phone.button((l) => l.contains('جاهز')));
              await phone.see('detective ${i + 1}');
              await phone.tap(find.byKey(ValueKey('suspect-${cases.first.suspects[i % 4].id}')));
            }
            await phone.wait(5);
            await phone.seeAll('who was right');
          });
        }
      });

      testWidgets('the daily puzzle', (tester) async {
        // The most to read, and the longest words to spell.
        final days = [for (var d = 0; d < puzzles.length; d++) d];
        List<int> most(int Function(DailyPuzzle p) of) => (days.toList()..sort((a, b) => of(puzzles[b]).compareTo(of(puzzles[a])))).take(4).toList();
        for (final day in {...most((p) => p.clues.join().length), ...most((p) => p.letters.length), ...most((p) => p.fact.length)}) {
          for (final (outcome, clues) in [(DailyOutcome.playing, 1), (DailyOutcome.playing, 5), (DailyOutcome.won, 5), (DailyOutcome.lost, 5)]) {
            final store = DailyStore.memory();
            await store.save(DailyStats(day: day, revealed: clues, outcome: outcome));
            await check(
              tester,
              'daily-$day-${outcome.name}-$clues',
              DailyScreen(now: dailyEpoch.add(Duration(days: day, hours: 12))),
              box: ProviderContainer(overrides: [dailyPuzzlesProvider.overrideWith((_) => puzzles), dailyStoreProvider.overrideWith((_) => store)]),
              (phone) => phone.seeAll('daily «${puzzles[day].answer}» ${outcome.name}, $clues clues'),
            );
          }
        }
      });

      ProviderContainer world() => ProviderContainer(overrides: [roadProvider.overrideWith((_) => road), poolsProvider.overrideWith((_) => pools)]);

      for (final who in ['new', 'played for years', 'at the end of the road']) {
        testWidgets('Harbouq’s world, $who', (tester) async {
          final saved = switch (who) {
            'new' => null,
            'played for years' => _veteran,
            _ => jsonEncode(_detective(road).toJson()),
          };
          SharedPreferences.setMockInitialValues({'harbouq_v2': ?saved});
          await check(tester, 'world', const HarbouqWorldScreen(), box: world(), (phone) => phone.seeAll('world'));
          await check(tester, 'ranks', const HarbouqAchievementsScreen(), box: world(), (phone) => phone.seeAll('ranks'));
          await check(tester, 'notebook', const NotebookScreen(), box: world(), (phone) => phone.seeAll('notebook'));
          await check(tester, 'road', const RoadScreen(), box: world(), (phone) async {
            for (final (i, c) in road.chapters.indexed) {
              tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(i);
              await phone.wait(1);
              await phone.see('road, ${c.id}');
            }
          });
          await check(tester, 'friends', const HarbouqFriendsScreen(), box: world(), (phone) async {
            await phone.seeAll('friends');
            await phone.press('عندي تحدي من صاحبي');
            await phone.see('pasting a code');
            final code = ChallengeCode(gameId: HarbouqGame.road.id, level: 'long_1', score: 1380, name: 'Mohammed Ali S', playerId: 'zz');
            await tester.enterText(find.byType(TextField), code.encode());
            await phone.wait(1);
            await phone.see('a code pasted');
            await phone.tap(find.text('افتح'));
            await phone.see('challenged');
          });
        });
      }

      testWidgets('the story of the masked one', (tester) async {
        for (final c in road.chapters) {
          for (final ending in const [false, true]) {
            final where = '${c.id} ${ending ? 'ending' : 'opening'}', beats = ending ? c.ending : c.opening;
            await check(tester, where.replaceAll(' ', '-'), StoryScreen(chapter: c, ending: ending, last: c == road.chapters.last), box: world(), (
              phone,
            ) async {
              if (!ending) {
                await phone.see('$where, its name');
                await tester.tapAt(size.center(Offset.zero));
              }
              for (var i = 0; i < beats.length; i++) {
                await phone.wait(8);
                await phone.see('$where ${i + 1}');
                if (ending || i + 1 < beats.length) await tester.tapAt(size.center(Offset.zero));
              }
              await phone.wait(4);
              if (ending) await phone.see('$where, the treasure');
            });
          }
          if (c.accused.isEmpty) continue;
          await check(tester, 'accuse-${c.id}', AccuseScreen(road: road, chapter: c, next: const Scaffold()), box: world(), (phone) async {
            await phone.seeAll('${c.id}: who is it?');
            for (final a in c.accused.where((a) => !a.isGuilty).take(2)) {
              await phone.tap(find.text(a.who.name));
            }
            await phone.press('هذول هم!');
            await phone.seeAll('${c.id}: not them');
          });
        }
      });

      /// Goes through the challenges of a game: as many as there are, or as
      /// [right] lets it go on.
      Future<void> playOn(WidgetTester tester, Phone phone, String where, {required bool Function(int i) right}) async {
        await phone.seeAll(where);
        await phone.press('يلا نبدأ');
        for (var i = 0; find.byType(HarbouqResultScreen).evaluate().isEmpty; i++) {
          expect(i, lessThan(30));
          final here = '$where ${i + 1}';
          if (phone.button((l) => l == 'فهمت، يلا!').evaluate().isNotEmpty) {
            await phone.wait(1);
            await phone.seeAll('$here, how it goes');
            await phone.press('فهمت، يلا!');
          }
          await phone.seeAll(here);
          final asked = _asked(tester);
          if (asked is WitnessView) {
            await phone.wait(14);
            await phone.seeAll('$here, asked');
          }
          final hint = find.text('عدسة');
          if (hint.evaluate().isNotEmpty) {
            await phone.tap(hint);
            await phone.see('$here, a hint');
          }
          // How each is answered is not what this looks at.
          _handle(tester).answer(right(i));
          await phone.wait(2);
          await phone.seeAll('$here, answered');
          await phone.tap(phone.button((l) => l == 'اللي بعده' || l == 'النتيجة'));
        }
        await phone.wait(8);
        await phone.seeAll('$where, the result');
      }

      testWidgets('every stop of the road', (tester) async {
        SharedPreferences.setMockInitialValues({'harbouq_v2': '{"lens":500}'});
        final problems = <String>[];
        for (final stop in road.stops) {
          final play = HarbouqPlayScreen.road(stop.id);
          await check(
            tester,
            stop.id,
            play,
            box: world(),
            into: problems,
            (phone) => playOn(tester, phone, stop.id, right: (i) => i > 0),
          );
        }
        expect(problems, isEmpty);
      });

      testWidgets('challenges without an end, and the one of the day', (tester) async {
        SharedPreferences.setMockInitialValues({'harbouq_v2': '{"lens":500,"xp":98765}'});
        final problems = <String>[];
        for (final g in [...HarbouqGame.puzzles, HarbouqGame.genius]) {
          final code = ChallengeCode(gameId: g.id, level: 's7788', score: 1380, solved: 4, name: 'Mohammed Ali S', playerId: 'zz');
          await check(
            tester,
            'run-${g.id}',
            HarbouqPlayScreen.run(g, challenge: code),
            box: world(),
            into: problems,
            (phone) => playOn(tester, phone, g.id, right: (i) => i < 5),
          );
        }
        expect(problems, isEmpty);
        await check(
          tester,
          'day',
          const HarbouqPlayScreen.daily(daily: 20270208),
          box: world(),
          (phone) => playOn(tester, phone, 'the day', right: (i) => i != 2),
        );
      });

      testWidgets('online: the way in', (tester) async {
        await check(tester, 'online', const OnlineScreen(), (phone) async {
          await phone.seeAll('online');
          await phone.press('افتح غرفة');
          await phone.seeAll('online, no name');
        });
      });

      for (final hosting in [true, false]) {
        testWidgets('online: a room of ten, ${hosting ? 'the host' : 'a guest'}', (tester) async {
          final rooms = TestRooms();
          final h = await RoomHost.open(
            rooms,
            RoomPlayer(id: 'h', name: longNames.first, emoji: playerEmojis.first),
            RoomContent(bank: longestBank(), cases: cases),
            clock: () => 0,
          );
          for (var i = 1; i < longNames.length; i++) {
            h.engine.join('p$i', longNames[i], playerEmojis[i]);
          }
          final screen = hosting
              ? RoomScreen(client: h.seat, host: h, cases: cases)
              : RoomScreen(client: RoomClient(rooms, h.code, 'p1'), cases: cases, name: longNames[1], emoji: playerEmojis[1]);
          await check(tester, 'room-${hosting ? 'host' : 'guest'}', screen, (phone) async {
            await phone.seeAll('lobby');
            await h.start(OnlineRound.values);
            for (var steps = 0; h.engine.state.phase != RoomPhase.finished; steps++) {
              expect(steps, lessThan(200));
              await phone.wait(1);
              final s = h.engine.state, at = '${s.currentRound!.name} ${s.phase.name}';
              await phone.seeAll(at);
              if (s.phase == RoomPhase.question) {
                final value = switch (s.prompt!.kind) {
                  'choice' => s.prompt!.answer,
                  'vote' => 'p2',
                  _ => h.engine.currentCase!.culprit,
                };
                for (final p in s.players.where((p) => p.id != (hosting ? 'h' : 'p1'))) {
                  h.engine.receive(p.id, {'type': 'answer', 'step': s.stepKey, 'value': value}, 0);
                }
                h.engine.pause(0);
                await phone.wait(4);
                await phone.seeAll('$at, waiting');
                h.engine.resume(0);
              }
              if (s.phase == RoomPhase.act) {
                final actor = s.prompt!.actor!;
                h.engine.receive(actor, {'type': 'act', 'step': s.stepKey, 'value': s.prompt!.word, 'got': actor == 'h' ? 'p1' : 'h'}, 0);
                await phone.wait(3);
                await phone.seeAll('$at, a word later');
              }
              await h.next();
            }
            await phone.wait(2);
            await phone.seeAll('the end');
            await h.close();
            await phone.wait(1);
            await phone.see('closed');
          });
        });
      }
    });
  }
}

/// The challenge on Harbouq's play screen, and what it is answered with.
Widget _asked(WidgetTester tester) {
  const games = {'_LiarView', 'WitnessView', '_EyeView', '_SafeView', '_CipherView', '_ThreadsView'};
  return tester.allWidgets.firstWhere((w) => games.contains('${w.runtimeType}'));
}

ChallengeHandle _handle(WidgetTester tester) => (_asked(tester) as dynamic).handle as ChallengeHandle;

/// Who has been to every stop of the road and has everything there is.
HarbouqProgress _detective(Road road) => HarbouqProgress(
  xp: 98765,
  levels: {
    HarbouqGame.road.id: {for (final s in road.stops) s.id: const LevelRecord(stars: 3, best: 1380, plays: 12)},
    for (final g in [...HarbouqGame.puzzles, HarbouqGame.genius])
      g.id: {HarbouqProgress.endless: const LevelRecord(stars: 3, best: 12380, plays: 120, most: 139)},
  },
  stats: {for (final s in Stat.values) s.name: 98765, for (final g in HarbouqGame.puzzles) 'solved:${g.id}': 1399},
  earned: {for (final a in achievements) a.id},
  name: 'عبدالمحسن خال',
  playerId: 'k3x9',
  lenses: 188,
  told: {
    for (final c in road.chapters) ...[c.openingId, c.endingId],
  },
);

/// What the phone of someone who plays every day has saved.
const _veteran =
    '{"xp":98765,"levels":{"liar":{"lv1":{"s":3,"b":560,"p":2},"lv2":{"s":2,"b":410,"p":1}},"eagle_eye":{"lv1":{"s":1,"b":1120,"p":4}},"trick":{"lv1":{"s":0,"b":40,"p":1}}},'
    '"lastGame":"liar","lastLevel":"lv2","stats":{"streak":4,"bestStreak":119,"correct":3100,"wrong":800,"plays":700,"ms":41200000,"cases":12},'
    '"earned":["first_clear","perfect_1"],"name":"عبدالمحسن خال","pid":"k3x9","dDay":20261226,"dStreak":133,"dScore":1420,"dMarks":"✅✅❌✅✅","dStart":20261226,'
    '"friends":{"a":{"n":"Mohammed Ali S","w":120,"l":111,"d":10,"s":1380},"b":{"n":"أم عبدالعزيزة","w":2,"l":1,"d":0,"s":380},'
    '"c":{"n":"هيا بنت سعود","w":0,"l":1,"d":0,"s":80},"e":{"n":"الأستاذ مشعل","w":2,"l":1,"d":0,"s":380}},"seen":[]}';
