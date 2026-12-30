import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/content/question_bank.dart';
import 'package:majlis/core/firebase_start.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/features/home/home_screen.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/features/setup/setup_screen.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/party_store.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/solo/rival.dart';
import 'package:majlis/solo/solo_game.dart';
import 'package:majlis/solo/solo_record.dart';
import 'package:majlis/solo/solo_screen.dart';
import 'package:majlis/solo/solo_setup.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'long_texts.dart';
import 'party_helpers.dart' show wholeBank;
import 'phone.dart';
import 'solo_walk.dart';

/// «تحدّى سلّوم» on the screen: whole evenings on small phones with the longest
/// texts there can be, and the ways in, from the home screen to the first
/// question. The rules of it are in solo_test.dart.
void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FirebaseStart.enabled = true;
  });
  tearDown(() => FirebaseStart.enabled = false);

  Player named(String name, [int id = 1]) => Player(id: id, name: name, emoji: playerEmojis[id], color: playerColors[id], avatar: playerAvatars[id]);

  /// Someone who has played a lot: all but the last of سلّوم have been beaten.
  const known = SoloRecord(
    tallies: {
      RivalForm.calm: (won: 12, lost: 10, drawn: 2),
      RivalForm.keen: (won: 14, lost: 21, drawn: 1),
      RivalForm.serious: (won: 10, lost: 32, drawn: 0),
      RivalForm.sharp: (won: 1, lost: 12, drawn: 0),
    },
    best: 12840,
    quickest: 212,
    traits: {'old': 26, 'late': 49, 'calm': 13, 'bold': 57, 'sweet': 22},
    against: RivalForm.sharp,
  );

  ProviderContainer box({
    List<Player> names = const [],
    SoloRecord record = const SoloRecord(),
    QuestionBank? bank,
    int luck = 5,
    Map<String, String> console = const {},
  }) => ProviderContainer(
    overrides: [
      partyStoreProvider.overrideWithValue(namesOf(names)),
      soloProvider.overrideWith(() => SoloController(random: Random(luck))),
      soloStoreProvider.overrideWithValue(SoloStore.memory()..keep(record)),
      remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(console)),
      questionBankProvider.overrideWith((_) => bank ?? wholeBank),
    ],
  );

  group('on small phones', () {
    late final longest = longestBank();
    for (final (what, size, bars, letters) in const [
      ('just enough room', Size(360, 778), EdgeInsets.symmetric(vertical: 24), 1.0),
      ('an old small phone', Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), 1.0),
      ('the browser of another app', Size(393, 640), EdgeInsets.zero, 1.0),
      ('a tall phone', Size(412, 915), EdgeInsets.only(top: 24, bottom: 48), 1.0),
      ('big letters', Size(360, 778), EdgeInsets.symmetric(vertical: 24), 1.3),
    ]) {
      Phone phone(WidgetTester tester, String name) =>
          Phone(tester, size: size, bars: bars, letters: letters, name: 'solo-${size.width.round()}x${size.height.round()}-$letters-$name');

      for (final (i, name) in longNames.take(2).indexed) {
        final wins = i == 0;
        testWidgets('$what: an evening ${wins ? 'won' : 'lost'}', (tester) async {
          final me = named(name), b = box(names: [me], record: known, bank: longest, luck: 7 + i);
          b.read(soloProvider.notifier).start(me: me, form: wins ? RivalForm.calm : RivalForm.sharp, length: SoloLength.long, bank: longest);
          expect(b.read(soloProvider)!.plan.toSet(), hasLength(SoloRound.values.length), reason: 'every kind of round comes by');
          final p = phone(tester, wins ? 'won' : 'lost');
          await p.use(b, const SoloScreen(), () => SoloWalk(p, b, bank: longest, wins: wins).play());
          expect(p.problems, isEmpty);
        });
      }

      testWidgets('$what: the set-up, and who plays', (tester) async {
        final names = [for (final (i, n) in longNames.indexed) named(n, i)];
        final p = phone(tester, 'setup');
        await p.use(box(names: names, record: known), const SoloSetupScreen(), () async {
          await p.seeAll('setup');
          await p.tap(find.bySemanticsLabel(RegExp('غيّر اللاعب')));
          await p.seeAll('who plays');
        });
        expect(p.problems, isEmpty);
        final fresh = phone(tester, 'fresh');
        await fresh.use(box(names: names.sublist(1, 2)), const SoloSetupScreen(), () => fresh.seeAll('setup, fresh'));
        expect(fresh.problems, isEmpty);
      });

      testWidgets('$what: the first name', (tester) async {
        final p = phone(tester, 'against');
        await p.use(box(), const SoloSetupScreen(), () async {
          await p.press('تحدّاه!', then: 2);
          await p.see('no name yet');
          tester.view.viewInsets = const FakeViewPadding(bottom: 290);
          await p.wait(1);
          await p.see('typing');
          await tester.enterText(find.byType(TextField), longNames.first);
          await p.wait(1);
          await p.see('typed');
          tester.view.viewInsets = FakeViewPadding.zero;
          await p.wait(1);
          await p.see('done typing');
        });
        expect(p.problems, isEmpty);
      });
    }
  });

  group('the way in', () {
    Future<void> open(WidgetTester tester, Widget home, ProviderContainer b, Future<void> Function(Phone phone) play) async {
      final phone = Phone(tester);
      await phone.use(b, home, () => play(phone));
      expect(phone.problems, isEmpty);
    }

    const against = 'تحدّى سلّوم';

    testWidgets('from the home screen, a first name and off', (tester) async {
      final b = box();
      await open(tester, const HomeScreen(), b, (phone) async {
        await phone.tap(find.text(against), then: 2);
        expect(find.byType(PlayersScreen), findsOneWidget, reason: 'nobody is here yet');
        await tester.enterText(find.byType(TextField), 'فهد');
        await phone.wait(1);
        await phone.press(against, then: 2);
        expect(find.byType(SoloSetupScreen), findsOneWidget);
        expect(b.read(rosterProvider).single.name, 'فهد');
        await phone.press('تحدّاه!', then: 3);
        expect(find.byType(SoloScreen), findsOneWidget);
        final s = b.read(soloProvider)!;
        expect((s.me.name, s.form, s.plan.length, s.pack), ('فهد', RivalForm.calm, SoloLength.normal.rounds, 'base'));
      });
    });

    testWidgets('one name on the names screen plays against him, two have a سهرة', (tester) async {
      await open(tester, const PlayersScreen(), box(names: [named('فهد')]), (phone) async {
        await phone.press(against, then: 2);
        expect(find.byType(SoloSetupScreen), findsOneWidget);
      });
      await open(tester, const PlayersScreen(), box(names: [named('فهد'), named('نورة', 2)]), (phone) async {
        expect(phone.button((l) => l == against), findsNothing);
        await phone.press('التالي', then: 2);
        expect(find.byType(SetupScreen), findsOneWidget);
      });
    });

    testWidgets('a name that is still in the field is not lost', (tester) async {
      final b = box(names: [named('فهد')]);
      await open(tester, const PlayersScreen(), b, (phone) async {
        await tester.enterText(find.byType(TextField), ' نورة ');
        await phone.wait(1);
        expect(phone.button((l) => l == against), findsNothing, reason: 'he is not alone any more');
        await phone.press('ضيف نورة');
        expect(b.read(rosterProvider).map((p) => p.name), ['فهد', 'نورة']);
        await tester.enterText(find.byType(TextField), 'نورة');
        await phone.wait(1);
        await phone.press('ضيف نورة');
        expect(b.read(rosterProvider), hasLength(2), reason: 'she is here already');
        await tester.enterText(find.byType(TextField), '');
        await phone.wait(1);
        await phone.press('التالي', then: 2);
        expect(find.byType(SetupScreen), findsOneWidget);
      });
    });

    testWidgets('with him switched off one name waits for a second', (tester) async {
      await open(tester, const PlayersScreen(), box(names: [named('فهد')], console: {'play_solo': 'false'}), (phone) async {
        expect(phone.button((l) => l == against), findsNothing);
        expect(phone.button((l) => l == 'ضيف لاعب ثاني'), findsOneWidget);
      });
    });

    testWidgets('somebody else on this phone takes over, and stays', (tester) async {
      final b = box(names: [named('فهد'), named('نورة', 2), named('سعود', 3)]);
      await open(tester, const SoloSetupScreen(), b, (phone) async {
        expect(b.read(soloMeProvider)!.name, 'فهد');
        await phone.tap(find.bySemanticsLabel(RegExp('غيّر اللاعب')));
        await phone.tap(find.text('نورة'));
        expect(b.read(soloMeProvider)!.name, 'نورة');
        expect(b.read(soloStoreProvider).record.me, 'نورة', reason: 'also the next time');

        // A new name comes to play.
        await phone.tap(find.bySemanticsLabel(RegExp('غيّر اللاعب')));
        await phone.tap(find.text('عدّل الأسماء'), then: 2);
        await tester.enterText(find.byType(TextField), 'ليان');
        await phone.wait(1);
        await phone.press(against, then: 2);
        expect(b.read(soloMeProvider)!.name, 'ليان');
        await phone.press('تحدّاه!', then: 3);
        expect(b.read(soloProvider)!.me.name, 'ليان');
      });
    });

    testWidgets('what is switched off from afar is not there', (tester) async {
      final b = box(names: [named('فهد')], console: {'solo_mind': 'false', 'round_proverb': 'false'});
      await open(tester, const SoloSetupScreen(), b, (phone) async {
        await tester.scrollUntilVisible(find.text(SoloRound.finger.label), 200, scrollable: find.byType(Scrollable).first);
        await phone.wait(1);
        for (final r in SoloRound.values) {
          expect(find.text(r.label), r == SoloRound.mind || r == SoloRound.proverb ? findsNothing : findsOneWidget, reason: r.label);
        }
        await phone.press('تحدّاه!', then: 3);
        expect(b.read(soloProvider)!.plan, isNot(anyOf(contains(SoloRound.mind), contains(SoloRound.proverb))));
      });
    });

    testWidgets('one of him who has not come yet says whom to beat first', (tester) async {
      final b = box(
        names: [named('فهد')],
        record: const SoloRecord(tallies: {RivalForm.calm: (won: 1, lost: 0, drawn: 0)}),
      );
      await open(tester, const SoloSetupScreen(), b, (phone) async {
        await phone.tap(find.text(RivalForm.serious.title));
        expect(find.textContaining('اغلب ${RivalForm.calm.title} مرة ثانية'), findsOneWidget);
        await phone.press('تحدّاه!', then: 3);
        expect(b.read(soloProvider)!.form, RivalForm.calm);
      });
    });
  });

  testWidgets('leaving asks first, and nothing goes on meanwhile', (tester) async {
    final me = named('فهد'), b = box(names: [me]);
    b
        .read(soloProvider.notifier)
        .start(me: me, form: RivalForm.calm, length: SoloLength.short, bank: wholeBank, off: {...SoloRound.values}..remove(SoloRound.dialect));
    final phone = Phone(tester);
    await phone.use(b, const SoloScreen(), () async {
      await phone.wait(1.5);
      await phone.press('يلا!', then: 3);
      await phone.press('يلا!', then: 2);
      expect(b.read(soloProvider)!.phase, SoloPhase.playing);
      await tester.binding.handlePopRoute();
      await phone.wait(60);
      expect(find.textContaining('تطلع؟'), findsOneWidget);
      expect(b.read(soloProvider)!.marks, isEmpty, reason: 'the clock stands');
      await phone.tap(find.text('لا، أكمّل'));
      await phone.wait(25);
      expect(b.read(soloProvider)!.marks, hasLength(1), reason: 'and goes on');
      await tester.binding.handlePopRoute();
      await phone.wait(1);
      await phone.tap(find.text('إيه، اطلع'));
      expect(b.read(soloProvider), isNull);
    });
    expect(phone.problems, isEmpty);
  });
}
