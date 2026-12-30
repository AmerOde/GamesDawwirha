import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/admin/content.dart';
import 'package:majlis/admin/desk.dart';
import 'package:majlis/admin/disk.dart';
import 'package:majlis/admin/fields.dart';
import 'package:majlis/admin/page.dart';
import 'package:majlis/admin/workbench.dart';
import 'package:majlis/content/release/release.dart';
import 'package:majlis/content/release/shelf.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/features/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_helpers.dart';
import 'content_helpers.dart';
import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The game that is tried out has sounds.
    for (final missing in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(missing), (_) async => null);
    }
  });

  final whole = GlobalKey(), shots = Platform.environment['SHOTS'];

  /// With `SHOTS=<folder>` it saves a picture of the page.
  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final image = await (whole.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      File('$shots/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  /// Reading files takes real time.
  Future<void> wait(WidgetTester tester, [bool Function()? until]) async {
    for (var i = 0; i < 200 && !(until?.call() ?? i > 5); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (until != null) expect(until(), isTrue);
  }

  Future<ProviderContainer> open(WidgetTester tester, FakeDesk desk, {FakeDisk? disk, Map<String, String> remote = const {}}) async {
    tester.view
      ..physicalSize = const Size(1440, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = ProviderContainer(
      overrides: [
        deskProvider.overrideWithValue(desk),
        diskProvider.overrideWithValue(disk ?? FakeDisk()),
        pageShelfProvider.overrideWithValue(MemoryShelf()),
        remoteStoreProvider.overrideWithValue(RemoteStore.memory()..keep(remote)),
      ],
    );
    addTearDown(box.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: whole,
        child: UncontrolledProviderScope(container: box, child: const ContentPage()),
      ),
    );
    await wait(tester);
    return box;
  }

  Finder field(String label) => find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == label);

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pump();
    await tester.tap(what);
    await wait(tester);
  }

  testWidgets('lets in only the owner', (tester) async {
    final desk = FakeDesk(who: null)..next = const Someone(uid: 'stranger-uid', name: 'x@example.com', owner: false);
    await open(tester, desk);
    await tap(tester, find.text('ادخل بحساب جوجل'));
    expect(find.textContaining('مش مسموح إله'), findsOneWidget);
    expect(find.text('stranger-uid'), findsOneWidget);
    expect(find.text('النشر'), findsNothing);
    await tap(tester, find.text('ادخل بحساب ثاني'));
    desk.next = const Someone(uid: 'owner-uid', name: 'owner@example.com', owner: true);
    await tap(tester, find.text('ادخل بحساب جوجل'));
    await wait(tester, () => find.text('النشر').evaluate().isNotEmpty);
  });

  testWidgets('a question is changed, checked, tried out and put out', (tester) async {
    final desk = FakeDesk();
    final box = await open(tester, desk);
    await wait(tester, () => find.textContaining('كروت الباقات').evaluate().isNotEmpty);
    await shoot(tester, 'admin_1_packs');

    await tap(tester, find.text('🧠 تحدي المعلومات').first);
    final first = contentFile('trivia_base.json').json.at((level: null, item: 0));
    await tap(tester, find.text(first['text'] as String));
    await shoot(tester, 'admin_2_question');

    // Something wrong with it: said at once, and it doesn't go out.
    await tester.enterText(field('السؤال'), 'وين البتراء');
    await wait(tester);
    expect(find.text('السؤال ما بيخلص بـ«؟»'), findsOneWidget);
    await tap(tester, find.text('النشر'));
    expect(find.textContaining('لازم يتصلّح قبل النشر'), findsOneWidget);
    await tap(tester, find.text('شوف وين'));
    await shoot(tester, 'admin_3_mistake');
    await tap(tester, find.text('السؤال ما بيخلص بـ«؟»'));

    // Back in its box, as it was left.
    expect(find.text('وين البتراء'), findsWidgets);
    await tester.enterText(field('السؤال'), 'وين البتراء الأثرية؟');
    await wait(tester);
    expect(find.text('السؤال ما بيخلص بـ«؟»'), findsNothing);
    await tap(tester, find.text('الفحص والتغييرات'));
    expect(find.textContaining('ما في ولا غلط'), findsOneWidget);
    expect(find.textContaining('وين البتراء الأثرية؟', findRichText: true), findsWidgets);
    await shoot(tester, 'admin_4_changes');

    // The real game, with the draft.
    await tap(tester, find.text('جرّبها'));
    await wait(tester, () => find.byType(HomeScreen).evaluate().isNotEmpty);
    await shoot(tester, 'admin_5_game');

    await tap(tester, find.text('النشر'));
    await tester.enterText(field('شو الجديد؟'), 'صلّحت سؤال البتراء');
    await tester.pump();
    await shoot(tester, 'admin_6_publish');
    await tap(tester, find.text('نزّل الإصدار'));
    await tap(tester, find.text('نزّله'));
    await wait(tester, () => desk.out.isNotEmpty);
    await wait(tester);
    expect(find.textContaining('الإصدار 1 نزل، ولسا ما حدا بيشوفه'), findsOneWidget);
    final text = utf8.decode(desk.files[desk.out.single.release.files['assets/content/trivia_base.json']]!);
    expect(text, contains('وين البتراء الأثرية؟'));
    await shoot(tester, 'admin_7_done');
    // Nobody plays it until the console says so, and then the page knows.
    expect(find.textContaining('عند الناس هلأ: المحتوى اللي جوّا التطبيق'), findsOneWidget);
    expect(box.read(draftProvider)!.content.number, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('something new, a copy, another order, gone, and a step back', (tester) async {
    final box = await open(tester, FakeDesk());
    await wait(tester, () => find.text('👀 مين فينا؟').evaluate().isNotEmpty);
    await tap(tester, find.text('👀 مين فينا؟').first);
    List<Object?> ids() {
      final file = box.read(draftProvider)!.content.files['who_base.json']!;
      return [
        for (final p in file.places)
          if (p != top) file.at(p)['id'],
      ];
    }

    final before = ids();
    await tap(tester, find.text('جديد'));
    expect(ids().length, before.length + 1);
    expect(ids().last, isNot(isIn(before)));
    expect(find.textContaining('ناقص أو فاضي'), findsWidgets);
    await tester.enterText(field('السؤال'), 'مين فينا أكثر واحد بيضحك على نكته قبل ما يخلصها؟');
    await wait(tester);
    expect(find.textContaining('ناقص أو فاضي'), findsNothing);
    await tap(tester, find.byTooltip('لفوق'));
    expect(ids()[ids().length - 2], isNot(isIn(before)));
    await tap(tester, find.text('نسخة منه'));
    expect(ids().length, before.length + 2);
    expect(ids().toSet().length, before.length + 2);
    await tap(tester, find.text('احذفه'));
    expect(ids().length, before.length + 1);
    for (var i = 0; i < 6 && box.read(draftProvider)!.before.isNotEmpty; i++) {
      await tap(tester, find.byTooltip('خطوة لورا'));
    }
    expect(ids(), before);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a new pack is made from the first box to the last', (tester) async {
    final box = await open(tester, FakeDesk());
    await wait(tester, () => find.text('جديد').evaluate().isNotEmpty);
    await tap(tester, find.text('جديد'));
    Json card() {
      final file = box.read(draftProvider)!.content.files['packs.json']!;
      return file.at((level: null, item: file.places.length - 2));
    }

    await tester.enterText(field('الاسم الثابت (id)'), 'eid');
    await tester.enterText(field('الاسم'), 'العيد');
    await tester.enterText(field('الإيموجي'), '🎊');
    // The form moves to the box that is written in.
    await wait(tester);
    await tap(tester, find.text('مخفية'));
    await tap(tester, find.text('شغّالة').last);
    // The checker calls a box by its name.
    expect(find.textContaining('«الفقرات اللي إلها أسئلة خاصة فيها» ناقص'), findsOneWidget);
    // What is picked far down stays in sight.
    final trivia = find.widgetWithText(FilterChip, '🧠 تحدي المعلومات');
    await tap(tester, trivia);
    expect(tester.getCenter(trivia).dy, inInclusiveRange(100, 880));
    await tester.enterText(field('شو بيقول سلّوم لما يختاروها'), 'كل عام وإنتم بخير!');
    await wait(tester);
    expect(card(), {
      'id': 'eid',
      'name': 'العيد',
      'emoji': '🎊',
      'state': 'on',
      'has': ['trivia'],
      'line': 'كل عام وإنتم بخير!',
    });
    // Now it wants its questions.
    await tap(tester, find.text('الفحص والتغييرات'));
    await tap(tester, find.text('الملف مش موجود'));
    await wait(tester);
    expect(find.byType(TextField), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a stop can be emptied and filled again, and a puzzle made anew', (tester) async {
    final box = await open(tester, FakeDesk());
    await wait(tester, () => find.text('👀 مين فينا؟').evaluate().isNotEmpty);
    const road = 'harbouq/road.json';
    Json file() => box.read(draftProvider)!.content.files[road]!;
    final files = find.byType(ListView).first, row = find.descendant(of: files, matching: find.text('🗺️ ورا الملثّم'));
    while (row.evaluate().isEmpty) {
      await tester.drag(files, const Offset(0, -300));
      await tester.pump();
    }
    await tap(tester, row);
    await tap(tester, find.text('majlis_1_1'));
    // Another one in its place keeps its name and what حربوق says to it.
    final was = file().at((level: 0, item: 0));
    await tap(tester, find.text('اعمل غيره'));
    await tap(tester, find.text('صعوبة 4'));
    final now = file().at((level: 0, item: 0));
    expect((now['id'], now['type'], now['intro']), (was['id'], was['type'], was['intro']));
    expect(jsonEncode(now['things']), isNot(jsonEncode(was['things'])));
    expect(box.read(checkProvider).$1, isEmpty);
    // The next one is open each time.
    for (var left = file().among((level: 0, item: 0)); left > 0; left--) {
      await tap(tester, find.text('احذفه'));
    }
    expect(file().places.where((p) => p.level == 0), [(level: 0, item: null)]);
    // The stop itself is open then, and the next one goes into it.
    await tap(tester, find.text('جديد'));
    expect(file().at((level: 0, item: 0)), containsPair('type', 'safe'));
    expect(file().keys, isNot(contains('items')));
    expect(box.read(checkProvider).$1, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a draft with changes isn’t left without asking', (tester) async {
    final box = await open(tester, FakeDesk()..put(1));
    await wait(tester, () => find.text('👀 مين فينا؟').evaluate().isNotEmpty);
    final start = box.read(draftProvider)!.content;
    await tap(tester, find.text('👀 مين فينا؟').first);
    await tap(tester, find.text('جديد'));
    await tester.enterText(field('السؤال'), 'مين فينا أكثر واحد بيضحك على نكته قبل ما يخلصها؟');
    await wait(tester);
    await tap(tester, find.text('النشر'));
    expect(find.textContaining('الإصدار 1 نزل من قبل'), findsOneWidget);
    await tap(tester, find.text('ابدأ مسودة منه').first);
    await tap(tester, find.text('لا، ارجع'));
    expect(box.read(draftProvider)!.content.start, start.start);
    await tap(tester, find.text('ابدأ مسودة منه').first);
    await tap(tester, find.text('اتركها'));
    await wait(tester, () => box.read(draftProvider)!.content.number == 1);
    // It is what went out already.
    await wait(tester, () => find.textContaining('فما في شي جديد ينزل').evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('every kind of item opens in its boxes', (tester) async {
    await open(tester, FakeDesk());
    await wait(tester, () => find.text('👀 مين فينا؟').evaluate().isNotEmpty);
    final files = find.byType(ListView).first;
    for (final (name, file) in [
      ('🎁 كروت الباقات', 'packs.json'),
      ('📜 كمّل المثل', 'proverbs_base.json'),
      ('🎡 أحكام العجلة', 'dares_base.json'),
      ('🗣️ تحدي اللهجات', 'dialects_base.json'),
      ('🕵️ القضايا', 'cases_base.json'),
      ('🔍 لغز اليوم', 'daily_base.json'),
      ('📖 فصول القصة', 'harbouq/chapters.json'),
      ('🗺️ ورا الملثّم', 'harbouq/road.json'),
      ('🔣 فك الشفرة', 'harbouq/cipher.json'),
      ('🤥 مين الكذّاب؟', 'harbouq/liar.json'),
    ]) {
      final row = find.descendant(of: files, matching: find.text(name));
      while (row.evaluate().isEmpty) {
        await tester.drag(files, const Offset(0, -300));
        await tester.pump();
      }
      await tap(tester, row.first);
      final json = contentFile(file).json;
      final item = json.at(json.places.firstWhere((p) => p.item == 1));
      await tap(tester, find.text('${item['id']}'));
      // All that it says is in some box.
      for (final f in fieldsOf(kindOf(file, item), place: (level: null, item: 0))) {
        final said = (f.choicesIn?.call(item, json.at(top)) ?? f.choices)?[item[f.name]] ?? item[f.name];
        for (final text in said is List ? said.whereType<String>() : [if (said is String) said]) {
          if (f.takes != Takes.texts || f.choices == null) expect(find.text(text), findsWidgets, reason: '$name: ${f.name}');
        }
      }
      await shoot(tester, 'admin_kind_${file.split('/').last.replaceAll('.json', '')}');
    }
  });

  testWidgets('files are brought in, and taken to GitHub', (tester) async {
    final disk = FakeDisk();
    final box = await open(tester, FakeDesk(), disk: disk);
    await wait(tester, () => find.text('استورد ملفات').evaluate().isNotEmpty);
    disk.picks = [
      ('trivia_eid.json', utf8.encode('{"pack": "eid", "items": [{"id": "ed1"}]}')),
      ('liar.json', utf8.encode(jsonEncode(contentFile('harbouq/liar.json').json))),
      ('eid.webp', Uint8List.fromList([1, 2, 3])),
    ];
    await tap(tester, find.text('استورد ملفات'));
    await wait(tester, () => find.text('🎁 صورة لباقة').evaluate().isNotEmpty);
    await tap(tester, find.text('🎁 صورة لباقة'));
    final content = box.read(draftProvider)!.content;
    expect(content.files.keys, containsAll(['trivia_eid.json', 'harbouq/liar.json']));
    expect(content.files, isNot(contains('liar.json')));
    expect(content.assets, {
      'assets/images/rounds/eid.webp': shaOf([1, 2, 3]),
    });

    disk.picks = [('خربان.json', utf8.encode('{"items": [}')), ('صورة.webp', Uint8List(1))];
    await tap(tester, find.text('استورد ملفات'));
    expect(find.textContaining('مكتوب غلط بالسطر 1'), findsOneWidget);
    expect(find.textContaining('الاسم لازم يكون إنجليزي'), findsOneWidget);
    await tap(tester, find.text('تمام'));

    await tap(tester, find.text('الفحص والتغييرات'));
    await wait(tester, () => find.text('نزّله').evaluate().isNotEmpty);
    await tap(tester, find.text('نزّله').first);
    expect(utf8.decode(disk.saved['trivia_eid.json']!), '{"pack": "eid", "items": [{"id": "ed1"}]}\n');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a number in the console that has no release', (tester) async {
    final box = await open(tester, FakeDesk(), remote: {'content_release': '9'});
    await wait(tester, () => find.textContaining('ما في إصدار رقمه 9').evaluate().isNotEmpty);
    await tap(tester, find.text('افتح اللي جوّا التطبيق'));
    await wait(tester, () => box.read(draftProvider) != null);
    expect(find.textContaining('ما بقدر أقارن'), findsOneWidget);
  });
}
