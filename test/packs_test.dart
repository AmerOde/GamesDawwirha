import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/cases/case_file.dart';
import 'package:majlis/content/audience.dart';
import 'package:majlis/content/packs.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/core/telemetry.dart';
import 'package:majlis/features/game/winner_view.dart';
import 'package:majlis/features/setup/setup_pieces.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/game_controller.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/online_setup.dart';
import 'package:majlis/online/room_screen.dart';
import 'package:majlis/widgets/art_image.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'content_helpers.dart';
import 'fonts.dart';
import 'online_helpers.dart' show TestRooms, cases;
import 'party_helpers.dart' show wholeBank;
import 'phone.dart';

/// The packs: which of them a phone gets, when, and what it shows of them.
void main() {
  late Errors errors;
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Telemetry.plug(errors = Errors());
  });
  tearDown(Telemetry.unplug);

  const dir = contentDir;
  Map<String, dynamic> card(String id, {String state = 'on', List<String> has = const ['trivia'], Map<String, Object> more = const {}}) => {
    'id': id,
    'name': id,
    'emoji': '🎲',
    'state': state,
    'has': has,
    'line': 'hi',
    ...more,
  };
  Files withCards(List<Map<String, dynamic>> cards, [Map<String, String?> more = const {}]) => Files({
    '$dir/packs.json': jsonEncode({'items': cards}),
    ...more,
  });
  final base = card('base', has: [for (final kind in ContentKind.values) kind.file]);
  T at<T>(String now, T Function() read) => withClock(Clock.fixed(DateTime.parse(now)), read);

  group('the cards', () {
    test('are shown in their order: on, locked, or not at all', () async {
      final packs = await loadPacks(
        withCards([card('ramadan'), card('travel', state: 'soon'), base, card('camping', state: 'hidden'), card('moon', state: 'orbiting')]),
      );
      expect([for (final p in packs) (p.id, p.on)], [('ramadan', true), ('travel', false), ('base', true)]);
      expect(errors.where, isEmpty);
    });

    test('one that is broken, or there twice, is left out and reported', () async {
      final packs = await loadPacks(withCards([base, card('ramadan')..remove('line'), card('youth'), card('youth')]));
      expect([for (final p in packs) p.id], ['base', 'youth']);
      expect(errors.where, ['packs.json item 2', 'packs.json item 4']);
    });

    test('without the base one there is no game', () async {
      for (final cards in [
        [card('ramadan')],
        [card('base', state: 'soon')],
        [card('base')..remove('has')],
      ]) {
        await expectLater(loadPacks(withCards(cards)), throwsFormatException);
      }
    });

    test('say which files are read, and one that is not there is reported', () async {
      final bank = await QuestionBank.loadBundled(
        withCards([
          base,
          card('ramadan', has: ['who', 'dialects']),
        ]),
      );
      Set<String> packs(ContentKind kind) => {for (final i in bank.of(kind)) i.pack};
      expect(packs(ContentKind.trivia), {'base'});
      expect(packs(ContentKind.who), {'base', 'ramadan'});
      expect(packs(ContentKind.dialects), {'base'});
      expect(errors.where, ['dialects_ramadan.json']);
    });

    test('a سهرة starts without the dialects, but not without its questions', () async {
      final bank = await QuestionBank.loadBundled(withCards([base], {'$dir/dialects_base.json': null}));
      expect(bank.of(ContentKind.dialects), isEmpty);
      expect(errors.where, ['dialects_base.json']);
      await expectLater(QuestionBank.loadBundled(withCards([base], {'$dir/who_base.json': null})), throwsFlutterError);
    });

    test('their order changes nothing in what is dealt', () async {
      Future<List<String>> dealt(List<Map<String, dynamic>> cards) async {
        final bank = await QuestionBank.loadBundled(withCards(cards));
        return [for (final q in ContentKind.trivia.deckFrom(bank, pack: 'family', rnd: Random(4)).drawMany(60)) q.id];
      }

      expect(await dealt([card('family'), card('youth'), base]), await dealt([base, card('youth'), card('family')]));
    });

    test('a pack that is locked or gone hands over to the base one', () async {
      final packs = await loadPacks(withCards([card('travel', state: 'soon'), base, card('ramadan')]));
      expect(
        [
          for (final id in ['ramadan', 'base', 'travel', 'space']) packToPlay(packs, id).id,
        ],
        ['ramadan', 'base', 'base', 'base'],
      );
    });
  });

  group('an evening with a pack', () {
    ContentPack pack(List<String> has, {List<Object>? says}) => ContentPack.fromJson(card('eid', has: has, more: {'says': ?says}));
    final eid = pack(['trivia', 'who', 'proverbs', 'dares']);

    test('has the rounds that the pack brings, and ✋ that needs nothing', () {
      expect(GameSettings.roundsFor(4, pack: eid), {RoundType.whoAmongUs, RoundType.proverb, RoundType.trivia, RoundType.fingers});
      expect(GameSettings.roundsFor(2, pack: eid), {RoundType.proverb, RoundType.trivia, RoundType.fingers});
      expect(GameSettings.roundsFor(4, pack: ContentPack.fromJson(base)), GameSettings.allRounds);
      // Too little of its own for a whole evening: the base pack fills in.
      expect(GameSettings.roundsFor(4, pack: pack(['trivia'])), GameSettings.allRounds);
      expect(GameSettings.roundsFor(2, pack: pack(['trivia', 'who'])), GameSettings.roundsFor(2));
    });

    test('takes from what the group had picked, or else all of its own', () {
      const picked = GameSettings(rounds: {RoundType.trivia, RoundType.dialect});
      expect(picked.fitTo(4, theme: eid).rounds, {RoundType.trivia});
      expect(const GameSettings(rounds: {RoundType.dialect}).fitTo(4, theme: eid).rounds, GameSettings.roundsFor(4, pack: eid));
    });

    test('has words of سلّوم for each round, as many as it likes', () async {
      final said = pack(
        ['who', 'trivia'],
        says: [
          {'round': 'who', 'text': 'أ'},
          {'round': 'trivia', 'text': 'ب'},
          {'round': 'who', 'text': 'ج'},
        ],
      );
      expect(said.says, {
        'who': ['أ', 'ج'],
        'trivia': ['ب'],
      });
      expect(pack(['who']).says, isEmpty);
      // One without its round is a mistake, not a pack that says it anywhere.
      final packs = await loadPacks(
        withCards([
          base,
          card(
            'eid',
            more: {
              'says': [
                {'text': 'أ'},
              ],
            },
          ),
        ]),
      );
      expect([for (final p in packs) p.id], ['base']);
      expect(errors.where, ['packs.json item 2']);
    });
  });

  group('a card with limits', () {
    const ramadan = {'from': '2027-02-08T00:00:00+03:00', 'to': '2027-03-10T00:00:00+03:00'};

    test('opens and closes at its hour, and only a locked one is shown before', () async {
      final [_, open, locked, promise] = await loadPacks(
        withCards([
          base,
          card('ramadan', more: ramadan),
          card('eid', state: 'soon', more: ramadan),
          card('travel', state: 'soon', more: {'to': ramadan['to']!}),
        ]),
      );
      for (final (now, openNow, shown) in [
        ('2027-02-07T20:59:59Z', false, [false, true, true]),
        ('2027-02-07T21:00:00Z', true, [true, true, true]),
        ('2027-03-09T20:59:59Z', true, [true, true, true]),
        ('2027-03-09T21:00:00Z', false, [false, false, false]),
      ]) {
        expect(at(now, () => [open.on, locked.on, promise.on]), [openNow, openNow, false], reason: now);
        expect(at(now, () => [open.shown, locked.shown, promise.shown]), shown, reason: now);
      }
      final opens = DateTime.parse(ramadan['from']!);
      expect(at('2027-01-01T00:00:00Z', () => (open.opensAt, locked.opensAt, promise.opensAt)), (opens, opens, null));
      expect(at('2027-02-20T00:00:00Z', () => locked.opensAt), isNull);
    });

    test('has its questions ready before it opens, and none when it never will here', () async {
      final bank = await at(
        '2027-01-01T00:00:00Z',
        () => QuestionBank.loadBundled(
          withCards([
            base,
            card('ramadan', more: ramadan),
            card('youth', state: 'soon', more: ramadan),
            card('family', state: 'soon'),
            card('football', more: {'app': '99'}),
            card('jordan', more: {'access': 'paid'}),
          ]),
        ),
      );
      expect({for (final q in bank.of(ContentKind.trivia)) q.pack}, {'base', 'ramadan', 'youth'});
      expect(errors.where, isEmpty);
    });

    test('for a newer version, or not free, is shown locked, whatever else it says', () async {
      final packs = await loadPacks(
        withCards([
          base,
          {'id': 'songs', 'name': 'أغاني', 'emoji': '🎵', 'state': 'on', 'app': '99', 'has': 7},
          {'id': 'vip', 'name': 'خاصة', 'emoji': '👑', 'state': 'on', 'access': 'paid'},
          {'id': 'gift', 'name': 'هدية', 'emoji': '🎁', 'state': 'on', 'access': 'by post'},
          card('old', more: {'app': '0.9'}),
        ]),
      );
      expect(
        [for (final p in packs) (p.id, p.on, p.shown, p.needsUpdate)],
        [('base', true, true, false), ('songs', false, true, true), ('vip', false, true, false), ('gift', false, true, false), ('old', true, true, false)],
      );
      expect(errors.where, isEmpty);
    });

    test('that makes no sense is left out, not opened to everyone', () async {
      final wrong = <Map<String, Object>>[
        {'from': '2027-02-08'},
        {'from': '2027-02-30T00:00:00+03:00'},
        {'from': ramadan['to']!, 'to': ramadan['from']!},
        {
          'countries': ['sa'],
        },
        {'countries': 'SA'},
        {'share': 120},
        {'share': '10'},
        {'app': 'new'},
      ];
      final packs = await loadPacks(withCards([base, for (final (i, more) in wrong.indexed) card('p$i', more: more)]));
      expect([for (final p in packs) p.id], ['base']);
      expect(errors.where, hasLength(wrong.length));
    });

    test('means nothing on the base one', () async {
      final packs = await loadPacks(
        withCards([
          {
            ...base,
            'from': '2099-01-01T00:00:00Z',
            'to': 'x',
            'countries': ['XX'],
            'share': 0,
            'app': '99',
            'access': 'paid',
          },
        ]),
      );
      expect((packs.single.on, packs.single.isFor(const Audience(lot: 1))), (true, true));
    });
  });

  group('who gets a pack', () {
    test('a phone keeps its place in the line, and every pack has another line', () {
      List<int> places(String pack) => [for (var lot = 0; lot < 2000; lot++) Audience(lot: lot).place(pack)];
      final line = places('ramadan');
      expect(line, everyElement(inInclusiveRange(0, 99)));
      for (final share in [10, 50, 90]) {
        expect(line.where((p) => p < share).length / 20, closeTo(share, 4));
      }
      final both = [for (final (i, p) in places('eid').indexed) p < 10 && line[i] < 10].where((both) => both).length;
      expect(both, lessThan(50), reason: 'not the same ten in a hundred for both');
      // These must never change: phones out there would lose what they have.
      expect(
        [
          for (final lot in [0, 1, 7, 1 << 29]) Audience(lot: lot).place('ramadan'),
        ],
        [73, 71, 5, 31],
      );
    });

    ContentPack pack(Map<String, Object> more) => ContentPack.fromJson(card('eid', more: more));

    test('by country, and nobody when it is not known', () {
      final gulf = pack({
        'countries': ['SA', 'KW'],
      });
      expect(
        [
          for (final c in ['SA', 'KW', 'JO', null]) gulf.isFor(Audience(lot: 1, country: c)),
        ],
        [true, true, false, false],
      );
      expect(pack(const {}).isFor(const Audience(lot: 1)), isTrue);
    });

    test('by share, from nobody to everyone', () {
      const phone = Audience(lot: 1);
      final place = phone.place('eid');
      expect(
        [
          for (final share in [0, place, place + 1, 100]) pack({'share': share}).isFor(phone),
        ],
        [false, false, true, true],
      );
    });

    ProviderContainer phone({Map<String, String> console = const {}, List<Map<String, dynamic>> cards = const []}) {
      final box = ProviderContainer(
        overrides: [
          remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console)),
          packCardsProvider.overrideWith((_) => loadPacks(withCards([base, ...cards]))),
        ],
      );
      addTearDown(box.dispose);
      return box;
    }

    test('a phone draws its number once', () async {
      final first = await phone().read(lotProvider.future);
      expect(await phone().read(lotProvider.future), first);
      SharedPreferences.setMockInitialValues({'lot_v1': '{"lot":5}'});
      expect(await phone().read(lotProvider.future), 5);
    });

    testWidgets('where it is comes from its connection, or else from its settings', (tester) async {
      tester.platformDispatcher.localeTestValue = const Locale('ar', 'JO');
      addTearDown(tester.platformDispatcher.clearLocaleTestValue);
      final cards = [
        for (final country in ['JO', 'SA'])
          card(
            country,
            more: {
              'countries': [country],
            },
          ),
      ];
      Future<String> last(Map<String, String> console) async => (await phone(console: console, cards: cards).read(packsProvider.future)).last.id;
      expect((await last({}), await last({'country': 'sa'}), await last({'country': 'KW'})), ('JO', 'SA', 'base'));
    });

    testWidgets('the console can take packs away at once, but not the base one', (tester) async {
      final cards = [
        card('ramadan'),
        card(
          'gulf',
          more: {
            'countries': ['SA'],
          },
        ),
        card('nobody', more: {'share': 0}),
        card('youth'),
      ];
      Future<List<String>> packs(Map<String, String> console) async => [
        for (final p in await phone(console: console, cards: cards).read(packsProvider.future)) p.id,
      ];
      expect(await packs({'country': 'SA'}), ['base', 'ramadan', 'gulf', 'youth']);
      expect(await packs({'country': 'KW', 'packs_off': 'youth، base'}), ['base', 'ramadan']);
    });
  });

  group('on the screen', () {
    /// Eight in the evening before a pack opens, wherever this runs.
    final now = DateTime(2027, 2, 7, 20);
    String time(DateTime d) => d.toUtc().toIso8601String();

    /// [home] with the packs on [cards], at [now].
    Future<void> open(
      WidgetTester tester,
      Widget home,
      List<Map<String, dynamic>> cards,
      Map<String, String> console,
      Future<void> Function(Phone phone, ProviderContainer box) play,
    ) async {
      final box = ProviderContainer(
        overrides: [
          remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console)),
          packCardsProvider.overrideWith((_) async => [for (final j in cards) ContentPack.fromJson(j)]),
          questionBankProvider.overrideWith((_) async => wholeBank),
          casesProvider.overrideWith((_) async => cases),
          onlineProvider.overrideWith((_) async => OnlineConnection(TestRooms(), 'me')),
        ],
      );
      for (final name in ['فهد', 'نورة', 'سعد']) {
        box.read(rosterProvider.notifier).add(name);
      }
      final phone = Phone(tester, size: const Size(450, 1800));
      await withClock(Clock.fixed(now), () => phone.use(box, home, () => play(phone, box)));
      expect(phone.problems, isEmpty);
    }

    testWidgets('the setup shows what there is now, and says what the rest wait for', (tester) async {
      final cards = [
        base,
        card('family'),
        card('ramadan', state: 'soon', more: {'from': time(DateTime(2027, 2, 8))}),
        card('eid', state: 'soon', more: {'from': time(DateTime(2027, 3, 9))}),
        card('songs', more: {'app': '99'}),
        card('travel', state: 'soon'),
        card('later', more: {'from': time(DateTime(2027, 2, 8))}),
        card('over', more: {'to': time(DateTime(2027, 2, 7))}),
        card('youth'),
      ];
      await open(tester, const SetupScreen(), cards, {'packs_off': 'youth', 'featured_pack': 'family'}, (phone, box) async {
        Finder chip(String id, {bool locked = false}) => find.byWidgetPredicate((w) => w is PackChip && w.pack.id == id && w.pack.on != locked);
        for (final id in ['base', 'family']) {
          expect(chip(id), findsOneWidget, reason: id);
          expect(
            find.descendant(of: chip(id), matching: find.text(id)),
            findsOneWidget,
            reason: id,
          );
        }
        for (final (id, says) in [
          ('ramadan', 'تفتح الساعة 12:00 بالليل'),
          ('eid', 'تفتح يوم 9 مارس'),
          ('songs', 'تحتاج نسخة أحدث من اللعبة'),
          ('travel', 'جاية قريب'),
        ]) {
          expect(
            find.descendant(of: chip(id, locked: true), matching: find.byIcon(Icons.lock_rounded)),
            findsOneWidget,
            reason: id,
          );
          await phone.tap(chip(id, locked: true));
          expect(find.textContaining('باقة $id 🎲 $says'), findsOneWidget);
          expect(box.read(settingsProvider).pack, 'base', reason: id);
        }
        for (final id in ['later', 'over', 'youth']) {
          expect(find.text(id), findsNothing, reason: id);
        }
        final star = find.descendant(of: chip('family'), matching: find.byType(ArtImage));
        expect(tester.widget<ArtImage>(star).asset, GameArt.star);
        await phone.tap(chip('family'));
        expect(box.read(settingsProvider).pack, 'family');
        await phone.see('setup, packs of all kinds');
      });
    });

    testWidgets('the rounds are those of the picked pack, and what is left out is said', (tester) async {
      final cards = [
        base,
        card('eid', has: ['trivia', 'who', 'proverbs']),
      ];
      await open(tester, const SetupScreen(), cards, const {}, (phone, box) async {
        Set<RoundType> offered() => {
          for (final t in GameSettings.allRounds)
            if (find.text(t.label).evaluate().isNotEmpty) t,
        };
        Finder chip(String id) => find.byWidgetPredicate((w) => w is PackChip && w.pack.id == id);
        expect(tester.getTopLeft(find.text('الباقة')).dy, lessThan(tester.getTopLeft(find.text('الفقرات')).dy), reason: 'the pack says which rounds there are');
        expect(offered(), GameSettings.allRounds);
        expect(find.textContaining('مو من باقة'), findsNothing);

        await phone.tap(chip('eid'));
        expect(offered(), {RoundType.whoAmongUs, RoundType.proverb, RoundType.trivia, RoundType.fingers});
        for (final t in [RoundType.actIt, RoundType.dialect]) {
          expect(find.text('${t.emoji} «${t.label}» مو من باقة eid'), findsOneWidget);
        }
        await phone.see('setup, the rounds of a pack');
        expect(box.read(settingsProvider).rounds, GameSettings.allRounds, reason: 'they come back with another pack');

        await phone.tap(chip('base'));
        expect(offered(), GameSettings.allRounds);
      });
    });

    testWidgets('a pack that closes between two سهرات hands over to the base one, and waits for its return', (tester) async {
      for (final (console, played) in [
        (const <String, String>{}, 'ramadan'),
        (const {'packs_off': 'ramadan'}, 'base'),
      ]) {
        final box = ProviderContainer();
        box
            .read(gameProvider.notifier)
            .start(
              roster: [for (var i = 0; i < 3; i++) Player(id: i + 1, name: 'لاعب ${i + 1}', emoji: playerEmojis[i], color: playerColors[i])],
              settings: const GameSettings(pack: 'ramadan'),
              teams: const {},
              bank: wholeBank,
            );
        final over = box.read(gameProvider)!;
        box.dispose();
        await open(tester, WinnerView(game: over), [base, card('ramadan')], console, (phone, box) async {
          box.read(settingsProvider.notifier).update((s) => s.copyWith(pack: 'ramadan'));
          await phone.wait(3);
          await phone.press('سهرة ثانية');
          expect(box.read(gameProvider)!.settings.pack, played);
          expect(box.read(settingsProvider).pack, 'ramadan');
        });
      }
    });

    testWidgets('an online room deals from the pack only while it can be played', (tester) async {
      for (final (console, played) in [
        (const <String, String>{}, 'ramadan'),
        (const {'packs_off': 'ramadan'}, 'base'),
      ]) {
        await open(tester, const OnlineScreen(), [base, card('ramadan')], console, (phone, box) async {
          box.read(settingsProvider.notifier).update((s) => s.copyWith(pack: 'ramadan'));
          await phone.press('افتح غرفة');
          expect(tester.widget<RoomScreen>(find.byType(RoomScreen)).host!.engine.content.trivia.draw().pack, played);
        });
      }
    });
  });
}
