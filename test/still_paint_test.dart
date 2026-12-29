import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/harbouq/widgets/evidence_board.dart';
import 'package:majlis/widgets/gold_frame.dart';
import 'package:majlis/widgets/juice.dart';
import 'package:majlis/widgets/medal.dart';
import 'package:majlis/widgets/paper.dart';
import 'package:majlis/widgets/show_card.dart';
import 'package:majlis/widgets/slab.dart';
import 'package:majlis/widgets/still_paint.dart';
import 'package:majlis/widgets/still_picture.dart';
import 'package:majlis/widgets/tokens.dart';

import 'fonts.dart';

void main() {
  setUpAll(loadAppFonts);
  final before = StillPaint.on;
  setUp(() => StillPaint.on = true);
  tearDown(() => StillPaint.on = before);

  /// The picture that each [StillPaint] shows, or each [of] that type, or null
  /// while it is drawn: the sheet it is on, and its place there.
  List<(ui.Image, Rect)?> pictures(WidgetTester tester, {Type of = StillPaint}) => [
    for (final box in tester.renderObjectList(find.byType(of)))
      switch ({for (final p in box.toDiagnosticsNode().getProperties()) p.name: p.value}) {
        {'sheet': final ui.Image sheet, 'picture': final Rect place} => (sheet, place),
        _ => null,
      },
  ];

  /// Nothing changes for so long that all of them have their picture.
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(StillPaint.rest);
    await tester.pump(const Duration(milliseconds: 100));
  }

  Widget page(List<Widget> children) => MaterialApp(
    home: Center(
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: children),
    ),
  );
  Widget slab(SlabLook look, {double wide = 200}) => Slab(
    look: look,
    child: SizedBox(width: wide, height: 50),
  );

  testWidgets('it is a picture from the first, and is drawn from when it changes until it has come to rest', (tester) async {
    await tester.pumpWidget(page([slab(SlabLook.violet)]));
    final violet = pictures(tester).single;
    expect(violet, isNotNull);
    // The same again: nothing has changed.
    await tester.pumpWidget(page([slab(SlabLook.violet)]));
    expect(pictures(tester), [violet]);
    // Another color, then another size.
    await tester.pumpWidget(page([slab(SlabLook.gold)]));
    expect(pictures(tester), [null]);
    await tester.pump(StillPaint.rest - const Duration(milliseconds: 1));
    expect(pictures(tester), [null]);
    await rest(tester);
    expect(pictures(tester).single, isNot(anyOf(isNull, violet)));
    await tester.pumpWidget(page([slab(SlabLook.gold, wide: 120)]));
    expect(pictures(tester), [null]);
    // As it was at first: that picture is still there.
    await tester.pumpWidget(page([slab(SlabLook.violet)]));
    expect(pictures(tester), [violet]);
  });

  testWidgets('those that look the same share one, and all of a screen are on one sheet', (tester) async {
    await tester.pumpWidget(page([slab(SlabLook.right), slab(SlabLook.right), slab(SlabLook.wrong), slab(SlabLook.wrong, wide: 90), const Medal(size: 40)]));
    final all = pictures(tester);
    expect(all, everyElement(isNotNull));
    expect({for (final (sheet, _) in all.nonNulls) sheet}, hasLength(1));
    expect(all[1], all[0]);
    final places = {for (final (_, place) in all.nonNulls) place}.toList();
    expect(places, hasLength(4));
    for (var i = 0; i < places.length; i++) {
      for (var j = 0; j < i; j++) {
        expect(places[i].overlaps(places[j]), isFalse);
      }
    }
    // Those that come later have one of their own, but for what is there already.
    await tester.pumpWidget(
      page([
        slab(SlabLook.right),
        slab(SlabLook.right),
        slab(SlabLook.wrong),
        slab(SlabLook.wrong, wide: 90),
        const Medal(size: 40),
        const Medal(size: 40),
        const Medal(size: 41),
      ]),
    );
    final now = pictures(tester);
    expect(now.take(5), all);
    expect(now[5], all[4]);
    expect(now[6]!.$1, isNot(all[4]!.$1));
  });

  testWidgets('what a list has ready below comes on the same sheet', (tester) async {
    await tester.pumpWidget(MaterialApp(home: ListView(children: [slab(SlabLook.right), const SizedBox(height: 600), slab(SlabLook.wrong)])));
    final below = tester.renderObjectList(find.byType(StillPaint, skipOffstage: false)).length;
    expect(below, 2);
    expect(pictures(tester), hasLength(1));
    final sheet = pictures(tester).single!.$1;
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    expect({for (final p in pictures(tester)) p?.$1}, {sheet});
  });

  testWidgets('what has no place on a sheet any more comes on the next one', (tester) async {
    tester.view
      ..physicalSize = const Size(2400, 6000)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Widget three(SlabLook look) => page([
      for (var i = 0; i < 3; i++)
        Slab(
          look: look,
          child: SizedBox(width: 380.0 + i, height: 300),
        ),
    ]);
    await tester.pumpWidget(three(SlabLook.night));
    expect({for (final p in pictures(tester)) p?.$1}, hasLength(3));
    expect(pictures(tester), everyElement(isNotNull));
    // Of those that have changed one has its turn at a time.
    await tester.pumpWidget(three(SlabLook.gold));
    expect(pictures(tester), everyElement(isNull));
    await rest(tester);
    expect([for (final p in pictures(tester)) p != null], [true, false, false]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect({for (final p in pictures(tester)) p?.$1}, hasLength(3));
    expect(pictures(tester), everyElement(isNotNull));
  });

  testWidgets('pictures nobody shows are let go when there are too many', (tester) async {
    final seen = <ui.Image>[];
    for (var i = 0; i < 6; i++) {
      await tester.pumpWidget(
        page([
          Slab(
            look: SlabLook.paper,
            child: SizedBox(width: 700.0 + i, height: 260),
          ),
        ]),
      );
      await rest(tester);
      seen.add(pictures(tester).single!.$1);
    }
    expect(seen.first.debugDisposed, isTrue);
    expect(seen.last.debugDisposed, isFalse);
  });

  testWidgets('there are none on what is one picture already, and none where they do not help', (tester) async {
    await tester.pumpWidget(page([StillPicture(child: slab(SlabLook.violet))]));
    await rest(tester);
    expect(pictures(tester), [null]);
    StillPaint.on = false;
    await tester.pumpWidget(page([slab(SlabLook.night)]));
    await rest(tester);
    expect(pictures(tester), [null]);
  });

  group('a whole card', () {
    List<(ui.Image, Rect)?> cards(WidgetTester tester) => pictures(tester, of: StillCard);

    /// Nothing changes for so long that all of them have their picture.
    Future<void> rest(WidgetTester tester) async {
      await tester.pump(StillCard.rest);
      await tester.pump();
    }

    Widget card(String text, {Widget? also}) => StillCard(
      child: Slab(
        look: SlabLook.violet,
        child: SizedBox(
          width: 300,
          height: 50,
          child: Row(
            children: [
              Text(text, style: const TextStyle(fontSize: 20)),
              ?also,
            ],
          ),
        ),
      ),
    );

    testWidgets('is a picture once it has come to rest, and is drawn from when anything on it changes', (tester) async {
      await tester.pumpWidget(page([card('one')]));
      expect(cards(tester), [null]);
      await tester.pump(StillCard.rest - const Duration(milliseconds: 1));
      await tester.pump();
      expect(cards(tester), [null]);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      final one = cards(tester).single;
      expect(one, isNotNull);
      // The same again: nothing has changed.
      await tester.pumpWidget(page([card('one')]));
      await rest(tester);
      expect(cards(tester), [one]);
      await tester.pumpWidget(page([card('two')]));
      expect(cards(tester), [null]);
      expect(one!.$1.debugDisposed, isTrue);
      await rest(tester);
      expect(cards(tester).single, isNotNull);
      // It is gone, and its picture too.
      final two = cards(tester).single!;
      await tester.pumpWidget(page([]));
      expect(two.$1.debugDisposed, isTrue);
    });

    testWidgets('is on one sheet with those that rest since then too', (tester) async {
      await tester.pumpWidget(page([card('one'), card('two'), card('three')]));
      await rest(tester);
      final all = cards(tester);
      expect({for (final c in all) c?.$1}, hasLength(1));
      expect({for (final c in all) c?.$2}, hasLength(3));
      // One that changes doesn't take the others with it.
      await tester.pumpWidget(page([card('one'), card('2'), card('three')]));
      expect(cards(tester), [all[0], null, all[2]]);
      await rest(tester);
      expect(cards(tester), [all[0], isNot(anyOf(isNull, all[1])), all[2]]);
    });

    testWidgets('has none with something on it that may move, and none on a phone', (tester) async {
      await tester.pumpWidget(page([card('one', also: const RepaintBoundary(child: Text('!'))), card('two')]));
      await rest(tester);
      expect(cards(tester), [isNull, isNotNull]);
      StillPaint.on = false;
      await tester.pumpWidget(page([card('three')]));
      await rest(tester);
      expect(cards(tester), [null]);
    });

    testWidgets('waits for the end of a scroll', (tester) async {
      await tester.pumpWidget(MaterialApp(home: ListView(children: [const SizedBox(height: 200), card('one'), const SizedBox(height: 2000)])));
      final finger = await tester.startGesture(const Offset(100, 300));
      for (var i = 0; i < 15; i++) {
        await finger.moveBy(const Offset(0, -4));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(cards(tester), [null]);
      await finger.up();
      await tester.pumpAndSettle();
      await rest(tester);
      await rest(tester);
      expect(cards(tester).single, isNotNull);
    });

    testWidgets('stays a picture while it is moved', (tester) async {
      await tester.pumpWidget(page([slab(SlabLook.violet).restless((a) => a.scaleXY(end: 1.1, duration: 700.ms))]));
      await rest(tester);
      final one = cards(tester).single;
      expect(one, isNotNull);
      await tester.pump(const Duration(milliseconds: 300));
      expect(cards(tester).first, one);
      await tester.pumpWidget(const SizedBox());
    });
  });

  /// How different the two are at the most in a patch of 8×8, of 255.
  double apart(Uint8List a, Uint8List b, int wide) {
    var worst = 0.0;
    for (var y = 0; y + 8 <= a.length ~/ 4 ~/ wide; y += 8) {
      for (var x = 0; x + 8 <= wide; x += 8) {
        var sum = 0;
        for (var i = 0; i < 64; i++) {
          for (var c = 0; c < 4; c++) {
            final at = ((y + i ~/ 8) * wide + x + i % 8) * 4 + c;
            sum += (a[at] - b[at]).abs();
          }
        }
        worst = max(worst, sum / 256);
      }
    }
    return worst;
  }

  for (final (what, thing) in [
    ('a slab', slab(SlabLook.violet)),
    ('a slab with a light around it', const Slab(look: SlabLook.night, rim: Colors.amber, radius: 30, child: SizedBox(width: 180, height: 70))),
    ('a medal', Medal.icon(Icons.check_rounded, size: 90, look: SlabLook.right)),
    ('a small medal', Medal.text('3', size: 25)),
    ('a star', const TokenRow(Token.star, 2, size: 40)),
    (
      'a card',
      const SizedBox(
        width: 280,
        height: 220,
        child: ShowCard(color: Colors.orange, child: SizedBox()),
      ),
    ),
    ('a golden frame', const GoldFrame(child: SizedBox(width: 200, height: 100))),
    ('paper', const PaperPhoto(size: 90, child: ColoredBox(color: Colors.teal))),
    (
      'a photo on a board',
      SizedBox(
        width: 170,
        height: 190,
        child: PinnedPhoto(
          picture: const ColoredBox(color: Colors.teal),
          title: 'عين الصقر',
          turn: -1.6,
          stamp: 'راجعة قريب',
          below: const Text('طالع زين', style: TextStyle(color: Colors.brown)),
          onTap: () {},
        ),
      ),
    ),
  ]) {
    testWidgets('$what looks the same as a picture', (tester) async {
      final whole = GlobalKey();
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final there = MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: whole,
            // Room for the shadows, and not on whole pixels.
            child: Padding(padding: const EdgeInsets.fromLTRB(20.3, 20.6, 20, 20), child: thing),
          ),
        ),
      );
      late int wide;
      Future<Uint8List> look({required bool kept}) async {
        StillPaint.on = kept;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(there);
        expect(pictures(tester), everyElement(kept ? isNotNull : isNull));
        await tester.pump(StillCard.rest);
        await tester.pump();
        expect(pictures(tester, of: StillCard), everyElement(kept ? isNotNull : isNull));
        return (await tester.runAsync(() async {
          final image = await (whole.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
          wide = image.width;
          return (await image.toByteData())!.buffer.asUint8List();
        }))!;
      }

      final drawn = await look(kept: false), still = await look(kept: true);
      expect(drawn.any((b) => b != 0), isTrue);
      // Its lines may be a part of a pixel further, but its shadow is all there.
      expect(apart(drawn, still, wide), inInclusiveRange(0.0001, 16), reason: what);
    });
  }
}
