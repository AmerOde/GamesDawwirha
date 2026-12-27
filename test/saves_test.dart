import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/party_store.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/engine/scoring.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'content_helpers.dart';
import 'fonts.dart';

/// Saves as the app wrote them in December 2026. They must stay readable.
const harbouqSave =
    '{"xp":735,"levels":{"liar":{"0":{"s":3,"b":560,"p":2},"1":{"s":2,"b":410,"p":1}},"eagle_eye":{"0":{"s":1,"b":120,"p":4}}},'
    '"lastGame":"liar","lastLevel":1,"stats":{"streak":4,"bestStreak":9,"correct":31,"wrong":8,"plays":7,"ms":412000,"cases":2},'
    '"earned":["first_clear","perfect_1"],"name":"عامر","pid":"k3x9","dDay":20261226,"dStreak":3,"dScore":420,"dMarks":"✅✅❌✅✅","dStart":20261226,'
    '"friends":{"q1w2":{"n":"سارة","w":2,"l":1,"d":0,"s":380}},"seen":["liar-0-q1w2-380"]}';

/// The same, as it is kept since the levels have names.
const harbouqSaveNow =
    '{"xp":735,"levels":{"liar":{"lv1":{"s":3,"b":560,"p":2},"lv2":{"s":2,"b":410,"p":1}},"eagle_eye":{"lv1":{"s":1,"b":120,"p":4}}},'
    '"lastGame":"liar","lastLevel":"lv2","stats":{"streak":4,"bestStreak":9,"correct":31,"wrong":8,"plays":7,"ms":412000,"cases":2},'
    '"earned":["first_clear","perfect_1"],"name":"عامر","pid":"k3x9","dDay":20261226,"dStreak":3,"dScore":420,"dMarks":"✅✅❌✅✅","dStart":20261226,'
    '"friends":{"q1w2":{"n":"سارة","w":2,"l":1,"d":0,"s":380}},"seen":["liar-0-q1w2-380"]}';
const dailySave = '{"played":14,"won":12,"streak":5,"best":8,"lastWonDay":25,"dist":[1,4,3,3,1],"day":25,"revealed":2,"wrong":1,"outcome":1}';
const casesSave = '{"c01":3,"c02":2,"c03":0}';

/// The app starts with [saved] on the phone.
Future<SharedPreferences> launch(Map<String, Object> saved) {
  SharedPreferences.setMockInitialValues(saved);
  return SharedPreferences.getInstance();
}

/// What is on the phone now, for the next launch.
Map<String, Object> kept(SharedPreferences p) => {for (final k in p.getKeys()) k: p.get(k)!};

/// A phone with no space left.
class _Full extends InMemorySharedPreferencesStore {
  _Full() : super.empty();
  @override
  Future<bool> setValue(String valueType, String key, Object value) => throw StateError('no space left');
}

final aRightAnswer = LevelResult(const [ChallengeOutcome(correct: true, ms: 2000, limitMs: 30000, hints: 0)]);

void main() {
  setUpAll(loadAppFonts);
  tearDown(() => SharedPreferences.setMockInitialValues({}));

  group('saves of the version in the store', () {
    test('are read in full', () async {
      final prefs = await launch({'harbouq_v1': harbouqSave, 'daily_v1': dailySave, 'cases_v1': casesSave});
      final p = HarbouqStore(prefs).progress;
      expect((p.record(HarbouqGame.liar, 'lv1').stars, p.record(HarbouqGame.liar, 'lv2').best, p.record(HarbouqGame.eagleEye, 'lv1').plays), (3, 410, 4));
      expect((p.lastGame, p.lastLevel), ('liar', 'lv2'));
      expect((p.stat(Stat.correct), p.stat(Stat.bestStreak), p.stat(Stat.cases)), (31, 9, 2));
      expect((p.name, p.playerId, p.dailyDay, p.dailyStreak, p.dailyMarks), ('عامر', 'k3x9', 20261226, 3, '✅✅❌✅✅'));
      expect((p.friends['q1w2']!.name, p.friends['q1w2']!.wins, p.seenCodes.length), ('سارة', 2, 1));
      expect(p.xp, greaterThanOrEqualTo(735), reason: 'plus what the met achievements pay');
      final d = DailyStore(prefs).stats;
      expect((d.played, d.won, d.streak, d.best, d.lastWonDay, d.outcome), (14, 12, 5, 8, 25, DailyOutcome.won));
      expect(d.dist, [1, 4, 3, 3, 1]);
      expect(CaseStore(prefs).progress.stars, {'c01': 3, 'c02': 2, 'c03': 0});
    });

    test('are written back in the same form', () {
      Map<String, dynamic> j(String s) => jsonDecode(s) as Map<String, dynamic>;
      expect(HarbouqProgress.fromPlaces(j(harbouqSave)).toJson(), j(harbouqSaveNow));
      expect(HarbouqProgress.fromJson(j(harbouqSaveNow)).toJson(), j(harbouqSaveNow));
      expect(HarbouqProgress.fromPlaces(const {}).toJson(), const HarbouqProgress().toJson());
      expect(DailyStats.fromJson(j(dailySave)).toJson(), j(dailySave));
    });
  });

  group('عالم حربوق from before its levels had names', () {
    test('goes on from there, and the old save stays for the older version', () async {
      var prefs = await launch({'harbouq_v1': harbouqSave});
      await HarbouqStore(prefs).finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      expect(prefs.getString('harbouq_v1'), harbouqSave);
      prefs = await launch(kept(prefs));
      final p = HarbouqStore(prefs).progress;
      expect(
        [
          for (final l in ['lv1', 'lv2', 'lv3']) p.record(HarbouqGame.liar, l).stars,
        ],
        [3, 2, 3],
      );
      expect((p.name, p.lastLevel, p.friends.length), ('عامر', 'lv3', 1));
    });

    test('a new save that cannot be read is worth no less than the old one', () async {
      final prefs = await launch({'harbouq_v1': harbouqSave, 'harbouq_v2': '{oops'});
      expect(HarbouqStore(prefs).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });

    test('its own spare copy counts too', () async {
      final prefs = await launch({'harbouq_v1': '{oops', 'harbouq_v1.bak': harbouqSave});
      expect(HarbouqStore(prefs).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });
  });

  group('a damaged save', () {
    test('comes back from its spare copy, and the damaged text is put aside', () async {
      // A good launch, then a level, then something goes wrong with the text.
      var prefs = await launch({'harbouq_v2': harbouqSaveNow});
      final xp = HarbouqStore(prefs).progress.xp;
      await HarbouqStore(prefs).finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      prefs = await launch({...kept(prefs), 'harbouq_v2': '{"xp": 5400, "levels": "oops"'});
      final store = HarbouqStore(prefs);
      expect(store.progress.xp, xp, reason: 'as at the start of the last good launch');
      expect(store.progress.name, 'عامر');
      await store.finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      expect(prefs.getString('harbouq_v2.broken'), contains('5400'));

      // From here on everything is in order again.
      prefs = await launch(kept(prefs));
      expect(HarbouqStore(prefs).progress.record(HarbouqGame.liar, 'lv3').stars, greaterThan(0));
      expect(HarbouqStore(prefs).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });

    test('without a spare copy starts over, and still loses nothing for good', () async {
      final prefs = await launch({'harbouq_v2': '{"xp": 5400, "levels": "oops"', 'daily_v1': '{oops', 'cases_v1': '[1]'});
      expect(HarbouqStore(prefs).progress.xp, 0);
      expect(DailyStore(prefs).stats.played, 0);
      expect(CaseStore(prefs).progress.total, 0);
      await HarbouqStore(prefs).bonus(10);
      await DailyStore(prefs).save(const DailyStats(played: 1));
      await CaseStore(prefs).record('c01', 2);
      expect(prefs.getString('harbouq_v2.broken'), contains('5400'));
      expect(prefs.getString('daily_v1.broken'), '{oops');
      expect(prefs.getString('cases_v1.broken'), '[1]');
      final next = await launch(kept(prefs));
      expect((HarbouqStore(next).progress.xp, DailyStore(next).stats.played, CaseStore(next).progress.total), (10, 1, 2));
    });

    test('is noticed on reading, not later on some screen', () async {
      for (final (key, text) in [
        ('harbouq_v2', '{"xp":5,"stats":{"correct":"many"}}'),
        ('harbouq_v2', '{"xp":5,"earned":[1]}'),
        ('harbouq_v2', '{"xp":5,"seen":[null]}'),
        ('harbouq_v2', '{"xp":5,"levels":{"liar":{"lv1":3}}}'),
        ('daily_v1', '{"played":5,"dist":[1,2]}'),
        ('daily_v1', '{"played":5,"dist":["a","b","c","d","e"]}'),
        ('daily_v1', '{"played":5,"outcome":9}'),
        ('cases_v1', '{"c01":"3"}'),
        ('cases_v1', 'null'),
      ]) {
        final prefs = await launch({key: text});
        switch (key) {
          case 'harbouq_v2':
            expect(HarbouqStore(prefs).progress.xp, 0, reason: text);
          case 'daily_v1':
            expect(DailyStore(prefs).stats.played, 0, reason: text);
          default:
            expect(CaseStore(prefs).progress.total, 0, reason: text);
        }
        await Future<void>.delayed(Duration.zero);
        expect(prefs.getString('$key.broken'), text);
      }
    });
  });

  test('the spare copy stays one launch behind', () async {
    final prefs = await launch({'cases_v1': casesSave});
    final store = CaseStore(prefs);
    expect(store.progress.total, 5);
    await store.record('c03', 3);
    expect(CaseStore(prefs).progress.total, 8);
    expect(prefs.getString('cases_v1.bak'), casesSave);
    final next = await launch(kept(prefs));
    expect(CaseStore(next).progress.total, 8);
    await Future<void>.delayed(Duration.zero);
    expect(next.getString('cases_v1.bak'), contains('"c03":3'));
  });

  test('a phone with no space left plays on', () async {
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = _Full();
    final store = HarbouqStore(await SharedPreferences.getInstance());
    final r = await store.finish(HarbouqGame.liar, 'lv1', aRightAnswer);
    expect(r.xp, greaterThan(0));
    expect(store.progress.record(HarbouqGame.liar, 'lv1').stars, 3);
  });

  group('the group', () {
    ProviderContainer app(SharedPreferences prefs) {
      final c = ProviderContainer(overrides: [partyStoreProvider.overrideWithValue(PartyStore(prefs))]);
      addTearDown(c.dispose);
      return c;
    }

    test('is there again next time: names, pictures, colors and settings', () async {
      final prefs = await launch({});
      final c = app(prefs);
      expect(c.read(rosterProvider), isEmpty);
      final roster = c.read(rosterProvider.notifier);
      for (final n in ['فهد', 'نورة', 'سعد']) {
        roster.add(n);
      }
      roster
        ..setEmoji(c.read(rosterProvider)[1], '🦅')
        ..setAvatar(c.read(rosterProvider)[2], playerAvatars[7])
        ..remove(c.read(rosterProvider)[0])
        ..add('هند');
      c
          .read(settingsProvider.notifier)
          .update((s) => s.copyWith(length: GameLength.long, pack: 'ramadan', bets: false, mode: GameMode.teams).toggleRound(RoundType.fingers));
      final before = c.read(rosterProvider);

      final next = app(await launch(kept(prefs)));
      final after = next.read(rosterProvider);
      expect([for (final p in after) (p.name, p.emoji, p.avatar, p.color)], [for (final p in before) (p.name, p.emoji, p.avatar, p.color)]);
      final s = next.read(settingsProvider);
      expect((s.length, s.pack, s.bets, s.duels, s.mode), (GameLength.long, 'ramadan', false, true, GameMode.teams));
      expect(s.rounds, GameSettings.allRounds.difference({RoundType.fingers}));

      // New players never share an id with the returning ones.
      next.read(rosterProvider.notifier).add('ماجد');
      expect({for (final p in next.read(rosterProvider)) p.id}, hasLength(4));
    });

    test('a save from another version keeps what this one knows', () {
      final p = Party.fromJson({
        'players': [
          {'name': 'فهد', 'emoji': '🛸', 'color': 42, 'avatar': 'assets/images/avatars/avatar_99.webp'},
          {'name': 'فهد', 'emoji': '😎', 'color': 0},
          for (var i = 0; i < 14; i++) {'name': 'لاعب $i', 'emoji': '😎', 'color': 1, 'avatar': playerAvatars.first},
        ],
        'settings': {
          'mode': 'battle',
          'length': 'endless',
          'pack': 'space',
          'off': ['karaoke', 'trivia'],
        },
      });
      expect(p.players, hasLength(PartyNumbers.maxPlayers));
      expect((p.players.first.name, p.players.first.avatar, playerEmojis.contains(p.players.first.emoji)), ('فهد', null, true));
      expect((p.settings.mode, p.settings.length), (GameMode.solo, GameLength.normal));
      // The pack is for the cards to judge: it may be one that comes back.
      expect(p.settings.pack, 'space');
      expect(packToPlay(packCards, p.settings.pack).id, 'base');
      expect(p.settings.rounds, GameSettings.allRounds.difference({RoundType.trivia}));
      final none = Party.fromJson({
        'settings': {
          'off': [for (final t in RoundType.values) t.name],
        },
      });
      expect(none.settings.rounds, GameSettings.allRounds, reason: 'never an empty سهرة');
    });

    testWidgets('whose pack is gone plays the base one, and finds its pack again when it is back', (tester) async {
      final store = PartyStore.memory()
        ..keep(
          players: [for (var i = 0; i < 3; i++) Player(id: i + 1, name: 'P$i', emoji: playerEmojis[i], color: playerColors[i])],
          settings: const GameSettings(pack: 'space'),
        );
      final c = ProviderContainer(
        overrides: [
          partyStoreProvider.overrideWithValue(store),
          seenStoreProvider.overrideWith((_) async => SeenStore.memory()),
          questionBankProvider.overrideWith((_) async => QuestionBank({for (final kind in ContentKind.values) kind: itemsOf(kind)})),
        ],
      );
      addTearDown(c.dispose);
      tester.view
        ..physicalSize = const Size(400, 3000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Directionality(textDirection: TextDirection.rtl, child: SetupScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      for (final p in packCards) {
        expect(find.text('${p.emoji} ${p.name}${p.on ? '' : ' 🔒'}'), findsOneWidget);
      }
      await tester.tap(find.text('يلا نبدأ'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(gameProvider)!.settings.pack, 'base');
      expect(store.party.settings.pack, 'space');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    test('a damaged one starts empty', () async {
      final c = app(await launch({'party_v1': '{"players":[{"name":5}]}'}));
      expect(c.read(rosterProvider), isEmpty);
      expect(c.read(settingsProvider).length, GameLength.normal);
    });

    testWidgets('the players screen greets it; «امسح الكل» clears it, and the names can come back', (tester) async {
      final prefs = await launch({
        'party_v1': jsonEncode(
          Party(
            players: [
              for (final (i, n) in ['فهد', 'نورة', 'سعد'].indexed) Player(id: i + 1, name: n, emoji: playerEmojis[i], color: playerColors[i]),
            ],
          ).toJson(),
        ),
      });
      final c = app(prefs);
      await tester.binding.setSurfaceSize(const Size(360, 640));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Directionality(textDirection: TextDirection.rtl, child: PlayersScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('نفس الشلّة'), findsOneWidget);
      expect(find.text('نورة'), findsOneWidget);
      await tester.tap(find.byTooltip('امسح الكل'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('نورة'), findsNothing);
      expect((jsonDecode(prefs.getString('party_v1')!) as Map)['players'], isEmpty);
      await tester.tap(find.text('رجّع الأسماء'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('نورة'), findsOneWidget);
      expect((jsonDecode(prefs.getString('party_v1')!) as Map)['players'], hasLength(3));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
