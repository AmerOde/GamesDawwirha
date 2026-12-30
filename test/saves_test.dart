import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/ads/ad_policy.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/content/seen_store.dart';
import 'package:majlis/core/music.dart';
import 'package:majlis/core/numbers.dart';
import 'package:majlis/core/saves.dart';
import 'package:majlis/core/sfx.dart';
import 'package:majlis/daily/daily_puzzle.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/features/setup/setup_pieces.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/party_store.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/harbouq/engine/progress.dart';
import 'package:majlis/harbouq/engine/scoring.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/online/online_setup.dart';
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
const smallSaves = <String, Object>{
  'seen_content_v1': <String>['t001', 'p004'],
  'ads_v1': '{"parties":3,"levels":11,"last":1798300000000,"removed":true}',
  'sfx.muted': true,
  'music_v1': false,
  'stats_v1': false,
  'online_me_v1': '{"name":"أبو فهد","emoji":"🦊"}',
  'open_room_v1': '{"code":"4821","at":1798300000000}',
};

late SharedPreferences phone;

/// The app starts with [saved] on the phone.
Future<Saves> launch(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  phone = await SharedPreferences.getInstance();
  return Saves.open();
}

/// What is on the phone now, for the next launch.
Map<String, Object> kept() => {for (final k in phone.getKeys()) k: phone.get(k)!};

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

  group('the list of what is kept', () {
    test('has the names phones already know', () {
      // Changing one here loses what players have under it. A save of a new
      // shape gets a new name, and reads the old one through SaveSlot.before.
      expect(
        {for (final s in Save.values) s.name: s.key},
        {
          'party': 'party_v1',
          'cases': 'cases_v1',
          'daily': 'daily_v1',
          'harbouq': 'harbouq_v2',
          'harbouqByPlace': 'harbouq_v1',
          'seen': 'seen_content_v1',
          'ads': 'ads_v1',
          'muted': 'sfx.muted',
          'music': 'music_v1',
          'stats': 'stats_v1',
          'onlineMe': 'online_me_v1',
          'openRoom': 'open_room_v1',
          'remote': 'remote_v1',
          'lot': 'lot_v1',
          'content': 'content_v1',
          'solo': 'solo_v1',
        },
      );
    });

    test('is whole: nothing else goes to the storage', () {
      final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
      expect(
        [
          for (final f in files)
            if (f.readAsStringSync().contains('package:shared_preferences')) f.uri.pathSegments.last,
        ],
        ['saves.dart'],
      );
    });
  });

  test('trying the game out touches nothing that is kept', () async {
    SharedPreferences.setMockInitialValues({'daily_v1': dailySave});
    final phone = SharedPreferencesStorePlatform.instance, before = await phone.getAll();
    Saves.onlyForNow();
    expect((await DailyStore.load()).stats.played, 0);
    await (await Saves.open()).keepFlag(Save.muted, true);
    expect((await Saves.open()).flag(Save.muted), isTrue);
    expect(before, hasLength(1));
    expect(await phone.getAll(), before);
  });

  group('saves of the version in the store', () {
    test('are read in full', () async {
      final saves = await launch({'harbouq_v1': harbouqSave, 'daily_v1': dailySave, 'cases_v1': casesSave});
      final p = HarbouqStore(saves).progress;
      expect((p.record(HarbouqGame.liar, 'lv1').stars, p.record(HarbouqGame.liar, 'lv2').best, p.record(HarbouqGame.eagleEye, 'lv1').plays), (3, 410, 4));
      expect((p.lastGame, p.lastLevel), ('liar', 'lv2'));
      expect((p.stat(Stat.correct), p.stat(Stat.bestStreak), p.stat(Stat.cases)), (31, 9, 2));
      expect((p.name, p.playerId, p.dailyDay, p.dailyStreak, p.dailyMarks), ('عامر', 'k3x9', 20261226, 3, '✅✅❌✅✅'));
      expect((p.friends['q1w2']!.name, p.friends['q1w2']!.wins, p.seenCodes.length), ('سارة', 2, 1));
      expect(p.xp, greaterThanOrEqualTo(735), reason: 'plus what the met achievements pay');
      final d = DailyStore(saves).stats;
      expect((d.played, d.won, d.streak, d.best, d.lastWonDay, d.outcome), (14, 12, 5, 8, 25, DailyOutcome.won));
      expect(d.dist, [1, 4, 3, 3, 1]);
      expect(CaseStore(saves).progress.stars, {'c01': 3, 'c02': 2, 'c03': 0});
    });

    test('are written back in the same form', () {
      Map<String, dynamic> j(String s) => jsonDecode(s) as Map<String, dynamic>;
      // From before there were lenses: those of the ranks they have are theirs.
      expect(HarbouqProgress.fromPlaces(j(harbouqSave)).toJson(), {...j(harbouqSaveNow), 'lens': 8});
      final now = {
        ...j(harbouqSaveNow),
        'lens': 2,
        'lensDay': 20261230,
        'told': ['majlis_opening', 'rules_safe'],
      };
      (now['levels'] as Map)['safe'] = {
        'endless': {'s': 1, 'b': 940, 'p': 2, 'm': 6},
      };
      expect(HarbouqProgress.fromJson(now).toJson(), now);
      expect(HarbouqProgress.fromPlaces(const {}).toJson(), const HarbouqProgress().toJson());
      expect(DailyStats.fromJson(j(dailySave)).toJson(), j(dailySave));
    });

    test('and so are the small ones', () async {
      final at = DateTime.fromMillisecondsSinceEpoch(1798300000000);
      var saves = await launch(smallSaves);
      final seen = await SeenStore.load(), ads = await AdPolicyStore.load(), me = await OnlineMe.load();
      expect(
        [
          for (final id in ['t001', 'p004', 'w001']) seen.seen(id),
        ],
        [true, true, false],
      );
      expect((ads.parties, ads.levels, ads.lastShown, ads.adsRemoved), (3, 11, at, true));
      expect((saves.flag(Save.muted), saves.flag(Save.music), saves.flag(Save.stats)), (true, false, false));
      expect((me!.name, me.emoji), ('أبو فهد', '🦊'));
      expect(openRoomNote(saves).read(), ('4821', at));

      saves = await launch({});
      expect(
        (saves.flag(Save.muted), saves.flag(Save.music), saves.flag(Save.stats), await OnlineMe.load(), openRoomNote(saves).read()),
        (null, null, null, null, null),
      );
      (await SeenStore.load())
        ..mark('t001')
        ..mark('p004');
      await AdPolicyStore.save(ads);
      await Sfx.instance.setMuted(true);
      Sfx.instance.mutedNotifier.value = false;
      await Music.instance.enable(false);
      Music.instance.enabled.value = true;
      await saves.keepFlag(Save.stats, false);
      await me.save();
      await openRoomNote(saves).write(('4821', at));
      expect(kept(), smallSaves);
    });
  });

  group('عالم حربوق from before its levels had names', () {
    test('goes on from there, and the old save stays for the older version', () async {
      var saves = await launch({'harbouq_v1': harbouqSave});
      await HarbouqStore(saves).finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      expect(phone.getString('harbouq_v1'), harbouqSave);
      saves = await launch(kept());
      final p = HarbouqStore(saves).progress;
      expect(
        [
          for (final l in ['lv1', 'lv2', 'lv3']) p.record(HarbouqGame.liar, l).stars,
        ],
        [3, 2, 3],
      );
      expect((p.name, p.lastLevel, p.friends.length), ('عامر', 'lv3', 1));
    });

    test('a new save that cannot be read is worth no less than the old one', () async {
      final saves = await launch({'harbouq_v1': harbouqSave, 'harbouq_v2': '{oops'});
      expect(HarbouqStore(saves).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });

    test('its own spare copy counts too', () async {
      final saves = await launch({'harbouq_v1': '{oops', 'harbouq_v1.bak': harbouqSave});
      expect(HarbouqStore(saves).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });
  });

  group('a damaged save', () {
    test('comes back from its spare copy, and the damaged text is put aside', () async {
      // A good launch, then a level, then something goes wrong with the text.
      var saves = await launch({'harbouq_v2': harbouqSaveNow});
      final xp = HarbouqStore(saves).progress.xp;
      await HarbouqStore(saves).finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      saves = await launch({...kept(), 'harbouq_v2': '{"xp": 5400, "levels": "oops"'});
      final store = HarbouqStore(saves);
      expect(store.progress.xp, xp, reason: 'as at the start of the last good launch');
      expect(store.progress.name, 'عامر');
      await store.finish(HarbouqGame.liar, 'lv3', aRightAnswer);
      expect(phone.getString('harbouq_v2.broken'), contains('5400'));

      // From here on everything is in order again.
      saves = await launch(kept());
      expect(HarbouqStore(saves).progress.record(HarbouqGame.liar, 'lv3').stars, greaterThan(0));
      expect(HarbouqStore(saves).progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    });

    test('without a spare copy starts over, and still loses nothing for good', () async {
      final saves = await launch({'harbouq_v2': '{"xp": 5400, "levels": "oops"', 'daily_v1': '{oops', 'cases_v1': '[1]'});
      expect(HarbouqStore(saves).progress.xp, 0);
      expect(DailyStore(saves).stats.played, 0);
      expect(CaseStore(saves).progress.total, 0);
      await HarbouqStore(saves).bonus(10);
      await DailyStore(saves).save(const DailyStats(played: 1));
      await CaseStore(saves).record('c01', 2);
      expect(phone.getString('harbouq_v2.broken'), contains('5400'));
      expect(phone.getString('daily_v1.broken'), '{oops');
      expect(phone.getString('cases_v1.broken'), '[1]');
      final next = await launch(kept());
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
        final saves = await launch({key: text});
        switch (key) {
          case 'harbouq_v2':
            expect(HarbouqStore(saves).progress.xp, 0, reason: text);
          case 'daily_v1':
            expect(DailyStore(saves).stats.played, 0, reason: text);
          default:
            expect(CaseStore(saves).progress.total, 0, reason: text);
        }
        await Future<void>.delayed(Duration.zero);
        expect(phone.getString('$key.broken'), text);
      }
    });
  });

  test('the spare copy stays one launch behind', () async {
    final saves = await launch({'cases_v1': casesSave});
    final store = CaseStore(saves);
    expect(store.progress.total, 5);
    await store.record('c03', 3);
    expect(CaseStore(saves).progress.total, 8);
    expect(phone.getString('cases_v1.bak'), casesSave);
    final next = await launch(kept());
    expect(CaseStore(next).progress.total, 8);
    await Future<void>.delayed(Duration.zero);
    expect(phone.getString('cases_v1.bak'), contains('"c03":3'));
  });

  test('a value of the wrong kind counts as nothing there', () async {
    final saves = await launch({'sfx.muted': 'yes', 'stats_v1': 1, 'seen_content_v1': 't001', 'online_me_v1': '{"name":5}', 'open_room_v1': '[]'});
    expect((saves.flag(Save.muted), saves.flag(Save.stats), await OnlineMe.load(), openRoomNote(saves).read()), (null, null, null, null));
    (await SeenStore.load()).mark('t002');
    expect(phone.getStringList('seen_content_v1'), ['t002'], reason: 'and it is kept again from here on');
  });

  test('forgetting a save forgets its copies and older names too', () async {
    final saves = await launch({'harbouq_v1': harbouqSave, 'harbouq_v2': '{oops', 'daily_v1': dailySave});
    final slot = SaveSlot(
      saves,
      Save.harbouq,
      parse: HarbouqProgress.fromJson,
      toJson: (p) => p.toJson(),
      before: const {Save.harbouqByPlace: HarbouqProgress.fromPlaces},
    );
    await slot.write(slot.read()!);
    expect(kept().keys.toSet(), {'harbouq_v1', 'harbouq_v1.bak', 'harbouq_v2', 'harbouq_v2.broken', 'daily_v1'});
    await slot.clear();
    expect(slot.read(), isNull);
    expect(kept(), {'daily_v1': dailySave});
  });

  test('a phone with no space left plays on', () async {
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = _Full();
    final saves = await Saves.open();
    final store = HarbouqStore(saves);
    final r = await store.finish(HarbouqGame.liar, 'lv1', aRightAnswer);
    expect(r.xp, greaterThan(0));
    expect(store.progress.record(HarbouqGame.liar, 'lv1').stars, 3);
    final seen = await SeenStore.load()
      ..mark('t001');
    expect(seen.seen('t001'), isTrue);
    await const OnlineMe('سعد', '🐪').save();
    await saves.keepFlag(Save.stats, false);
    await openRoomNote(saves).write(('4821', DateTime(2027)));
  });

  group('the group', () {
    ProviderContainer app(Saves saves) {
      final c = ProviderContainer(overrides: [partyStoreProvider.overrideWithValue(PartyStore(saves))]);
      addTearDown(c.dispose);
      return c;
    }

    test('is there again next time: names, pictures, colors and settings', () async {
      final saves = await launch({});
      final c = app(saves);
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

      final next = app(await launch(kept()));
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
        expect(find.descendant(of: find.byType(PackChip), matching: find.text(p.name)), findsOneWidget);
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
      final saves = await launch({
        'party_v1': jsonEncode(
          Party(
            players: [
              for (final (i, n) in ['فهد', 'نورة', 'سعد'].indexed) Player(id: i + 1, name: n, emoji: playerEmojis[i], color: playerColors[i]),
            ],
          ).toJson(),
        ),
      });
      final c = app(saves);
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
      expect((jsonDecode(phone.getString('party_v1')!) as Map)['players'], isEmpty);
      await tester.tap(find.text('رجّع الأسماء'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('نورة'), findsOneWidget);
      expect((jsonDecode(phone.getString('party_v1')!) as Map)['players'], hasLength(3));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
