import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/players/players_screen.dart';
import 'package:majlis/game/models.dart';
import 'package:majlis/game/names.dart';
import 'package:majlis/game/setup_providers.dart';
import 'package:majlis/online/online_screen.dart';
import 'package:majlis/online/online_setup.dart';
import 'package:majlis/online/room_faces.dart';
import 'package:majlis/widgets/player_avatar.dart';
import 'package:majlis/widgets/player_bust.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fonts.dart';
import 'phone.dart';

/// A new player starts with a picture that goes with their name.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('a name', () {
    /// The two lists as they are written in the file.
    List<String> written(String list) {
      final file = File('lib/game/names.dart').readAsStringSync();
      final from = file.indexOf('static const $list ='), to = file.indexOf(';', from);
      return [for (final line in RegExp("'([^']*)'").allMatches(file.substring(from, to))) ...line[1]!.trim().split(' ')];
    }

    test('of either list is known as that, and none is on both', () {
      final his = written('_his'), hers = written('_hers');
      expect(his.length, greaterThan(800));
      expect(hers.length, greaterThan(900));
      expect([
        for (final name in his)
          if (Face.of(name) != Face.man) name,
      ], isEmpty);
      expect([
        for (final name in hers)
          if (Face.of(name) != Face.woman) name,
      ], isEmpty);
      for (final list in [his, hers]) {
        final seen = <String>{};
        expect(list.where((n) => !seen.add(n)), isEmpty, reason: 'written twice');
      }
    });

    void all(Face? face, String what, List<String> names) => test('$what: ${face?.name ?? 'nobody knows'}', () {
      expect({for (final name in names) name: Face.of(name)}, {for (final name in names) name: face});
    });

    all(Face.man, 'however it is written', [
      'أحمد',
      'احمد',
      ' أَحْمَد ',
      'أحمد 2',
      'أحمد😎',
      'أحمد ع',
      'محمـــد',
      'خااااالد',
      'علي',
      'على',
      'مؤيد',
      'وايل',
      'حمزه',
      'Khaled',
      'AHMAD',
      'د. خالد',
    ]);
    all(Face.woman, 'however it is written', [
      'سارة',
      'ساره',
      'سَارَة',
      'سارة 2',
      'ساااارة 😍',
      'هدى',
      'هدي',
      'عائشة',
      'عايشه',
      'رؤى',
      'آية',
      'اية',
      'Sara',
      'NOURA',
      'د. سارة',
    ]);
    all(Face.man, 'one of more words', [
      'أبو محمد',
      'ابو نورة',
      'بو خالد',
      'أبوخالد',
      'بوسعود',
      'Abu Ali',
      'عبد الرحمن',
      'عبدالله',
      'عبدو',
      'Abdullah',
      'نور الدين',
      'سيف الدين',
      'نورالدين',
      'زين العابدين',
      'محمد نور',
      'الوليد',
      'الشيخ محمد',
    ]);
    all(Face.woman, 'one of more words', [
      'أم خالد',
      'ام نورة',
      'امخالد',
      'Um Ali',
      'نور الهدى',
      'زين الشرف',
      'هبة الله',
      'فاطمة الزهراء',
      'العنود',
      'الريم',
      'الجوهرة',
      'البندري',
      'الجازي',
    ]);
    all(Face.man, 'at home', ['بابا', 'جدو', 'عمو أحمد', 'خالي', 'أخوي', 'الحاج']);
    all(Face.woman, 'at home', ['ماما', 'تيتا', 'عمتي', 'خالتو سعاد', 'أختي', 'الحجة']);
    // Whoever puts one of these on a list has to take it off here first.
    all(null, 'both are called that', [
      ...[
        'نور',
        'جود',
        'رضا',
        'صباح',
        'جهاد',
        'نضال',
        'وسام',
        'نهاد',
        'ريان',
        'زين',
        'ورد',
        'شمس',
        'مجد',
        'وئام',
        'إحسان',
        'تيسير',
        'إكرام',
        'نسيم',
        'سلام',
        'جوان',
        'صفاء',
      ],
      ...['نور محمد', 'Nour', 'يسرى'],
    ]);
    all(null, 'no name', ['', '  ', '😎', '7', 'س', 'أم', 'أبو', 'أنا', 'الله', 'لاعب 1', 'بطيخة', 'الكابتن', 'xyz', 'ق ق']);
  });

  group('around one phone', () {
    ({ProviderContainer box, RosterController roster}) open() {
      final box = ProviderContainer();
      return (box: box, roster: box.read(rosterProvider.notifier));
    }

    /// Which file: 1 to 12, or null for an emoji.
    int? number(Player p) => p.avatar == null ? null : playerAvatars.indexOf(p.portrait!) + 1;

    test('the portraits of men and women take turns', () {
      // As they are in assets/images/avatars. New pictures have to keep to it.
      expect([for (final a in playerAvatars) Face.on(a)], [for (var i = 0; i < 6; i++) ...Face.values]);
    });

    test('everybody gets a portrait that fits, and a name nobody knows the next one', () {
      final (:box, :roster) = open();
      addTearDown(box.dispose);
      for (final name in ['خالد', 'سارة', 'ماجد', 'فهد', 'بطيخة', 'نور', 'أم خالد']) {
        expect(roster.add(name), isNull);
      }
      expect(box.read(rosterProvider).map(number), [1, 2, 3, 5, 4, 6, 8]);
    });

    test('the seventh woman gets an emoji of her own, not a man’s portrait', () {
      final (:box, :roster) = open();
      addTearDown(box.dispose);
      for (final name in ['سارة', 'نورة', 'ريم', 'هند', 'مها', 'لينا', 'منى', 'ماجد']) {
        expect(roster.add(name), isNull);
      }
      final all = box.read(rosterProvider);
      expect(all.map(number), [2, 4, 6, 8, 10, 12, null, 1]);
      expect(all.map((p) => p.emoji).toSet(), hasLength(8));
      // One leaves, and the next has a portrait again.
      roster
        ..remove(all.first)
        ..add('دانة');
      expect(number(box.read(rosterProvider).last), 2);
    });

    test('what is picked by hand stays, whatever the name', () {
      final (:box, :roster) = open();
      addTearDown(box.dispose);
      roster
        ..add('سارة', avatar: playerAvatars[0])
        ..add('خالد', emoji: '🐎');
      final [sara, khaled] = box.read(rosterProvider);
      expect((number(sara), number(khaled), khaled.emoji), (1, null, '🐎'));
      roster.setAvatar(khaled, playerAvatars[1]);
      expect(number(box.read(rosterProvider).last), 2);
    });

    test('the pictures to have ready are one of each', () {
      final (:box, :roster) = open();
      addTearDown(box.dispose);
      expect(roster.nextPortraits, {playerAvatars[0], playerAvatars[1]});
      roster.add('خالد');
      expect(roster.nextPortraits, {playerAvatars[2], playerAvatars[1]});
    });

    /// The portrait beside the name that is being typed.
    int? beside(WidgetTester tester) {
      final field = tester.getRect(find.byType(TextField));
      final near = tester
          .widgetList<PlayerAvatar>(find.byType(PlayerAvatar))
          .where((a) => (tester.getCenter(find.byWidget(a)).dy - field.center.dy).abs() < 30);
      final avatar = near.single.avatar;
      return avatar == null ? null : playerAvatars.indexOf(avatar) + 1;
    }

    testWidgets('the picture turns with the name while it is typed, until one is picked', (tester) async {
      final box = ProviderContainer(), phone = Phone(tester);
      await phone.use(box, const PlayersScreen(), () async {
        Future<int?> type(String name) async {
          await tester.enterText(find.byType(TextField), name);
          await phone.wait(1);
          return beside(tester);
        }

        expect(beside(tester), 1);
        expect([await type('سا'), await type('سارة'), await type('سار'), await type('خالد'), await type('نور'), await type('نورة')], [1, 2, 1, 1, 1, 2]);
        await phone.press('ضيف نورة');
        expect(number(box.read(rosterProvider).single), 2, reason: 'what was seen is what she gets');
        expect((beside(tester), await type('ريم')), (1, 4));
        // The next is picked by hand, and typed on.
        await phone.tap(find.bySemanticsLabel('غيّر الصورة').first, then: 2);
        await phone.tap(find.byWidgetPredicate((w) => w is PlayerAvatar && w.avatar == playerAvatars[10]), then: 2);
        expect(beside(tester), 11);
        expect(await type('ريما'), 11);
        await phone.press('ضيف ريما');
        expect(number(box.read(rosterProvider).last), 11);
        expect(await type('هند'), 4, reason: 'that was only for her');
      });
      expect(phone.problems, isEmpty);
    });

    testWidgets('and so does whoever stands up against سلّوم', (tester) async {
      final phone = Phone(tester);
      await phone.use(ProviderContainer(), PlayersScreen(against: () {}), () async {
        String? standing() => tester.widgetList<PlayerBust>(find.byType(PlayerBust)).first.avatar;
        await tester.enterText(find.byType(TextField), 'سارة');
        await phone.wait(1);
        expect(standing(), playerAvatars[1]);
        await tester.enterText(find.byType(TextField), 'سالم');
        await phone.wait(1);
        expect(standing(), playerAvatars[0]);
        await phone.seeAll('who is against him');
      });
      expect(phone.problems, isEmpty);
    });
  });

  group('with friends far away', () {
    test('a face goes with the name, and an emoji with everybody', () {
      for (var i = 0; i < 40; i++) {
        expect(Face.on(RoomFaces.portrait(RoomFaces.any('سارة'))!), Face.woman);
        expect(Face.on(RoomFaces.portrait(RoomFaces.any('خالد'))!), Face.man);
      }
      expect({for (var i = 0; i < 100; i++) RoomFaces.any('سارة')}, hasLength(greaterThan(3)), reason: 'not all of them the same');
      expect(playerEmojis.every((e) => RoomFaces.fits(e, 'سارة') && RoomFaces.fits(e, 'خالد')), isTrue);
    });

    Future<void> open(WidgetTester tester, ProviderContainer box, Future<void> Function(Phone phone, Future<String> Function(String name) type) play) async {
      final phone = Phone(tester, size: const Size(390, 844));
      await phone.use(box, const OnlineScreen(), () async {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await phone.wait(1);
        await play(phone, (name) async {
          await tester.enterText(find.byType(TextField).first, name);
          await phone.wait(1);
          return _shown(tester);
        });
      });
      expect(phone.problems, isEmpty);
    }

    Face? faceOf(String sign) => switch (RoomFaces.portrait(sign)) {
      null => null,
      final art => Face.on(art),
    };

    testWidgets('the face turns with the name', (tester) async {
      await open(tester, ProviderContainer(), (phone, type) async {
        final her = await type('سارة');
        expect(faceOf(her), Face.woman);
        expect(await type('سارة ع'), her, reason: 'it stays while it fits');
        expect(faceOf(await type('خالد')), Face.man);
        await phone.see('a face that goes with the name');
      });
    });

    testWidgets('also when it is somebody else than the first of the group here', (tester) async {
      final box = ProviderContainer();
      box.read(rosterProvider.notifier).add('خالد');
      await open(tester, box, (phone, type) async {
        expect(_shown(tester), RoomFaces.signOf(playerAvatars[0]));
        expect(faceOf(await type('سارة')), Face.woman);
      });
    });

    testWidgets('one that was picked stays, also the next time', (tester) async {
      const picked = '🧢';
      await tester.runAsync(const OnlineMe('سارة', picked).save);
      await open(tester, ProviderContainer(), (phone, type) async {
        expect(_shown(tester), picked);
        expect(await type('سار'), picked);
        expect(await type('سارة م'), picked);
      });
      SharedPreferences.setMockInitialValues({});
      await open(tester, ProviderContainer(), (phone, type) async {
        final his = find.byWidgetPredicate((w) => w is PlayerAvatar && w.size < 60 && w.emoji != _shown(tester) && faceOf(w.emoji) == Face.man).hitTestable();
        final mine = tester.widget<PlayerAvatar>(his.first).emoji;
        await phone.tap(his.first, then: 1);
        expect(_shown(tester), mine);
        expect(await type('سارة'), mine);
      });
    });
  });
}

/// The face beside the name for a room.
String _shown(WidgetTester tester) => tester.widgetList<PlayerAvatar>(find.byType(PlayerAvatar)).firstWhere((a) => a.size == 74).emoji;
