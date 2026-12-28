import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:majlis/widgets/game_logo.dart';
import 'package:majlis/widgets/still_picture.dart';
import 'package:majlis/widgets/wheel_ring.dart';

import 'fonts.dart';

/// A picture that comes when it is told to.
class _Late extends ImageProvider<_Late> {
  final _here = Completer<ImageInfo>();
  void comes(ui.Image image) => _here.complete(ImageInfo(image: image));

  @override
  Future<_Late> obtainKey(ImageConfiguration configuration) async => this;
  @override
  ImageStreamCompleter loadImage(_Late key, ImageDecoderCallback decode) => OneFrameImageStreamCompleter(_here.future);
}

void main() {
  setUpAll(loadAppFonts);

  Finder shot() => find.byType(SnapshotWidget);
  bool taken(WidgetTester tester) => tester.widget<SnapshotWidget>(shot()).controller.allowSnapshotting;
  double sharp(WidgetTester tester) => MediaQuery.devicePixelRatioOf(tester.element(shot()));
  Future<void> rest(WidgetTester tester) async {
    await tester.pump(StillPicture.rest);
    await tester.pump();
  }

  testWidgets('it is drawn until it has come on, and rested for a moment', (tester) async {
    final entrance = AnimationController(vsync: tester, duration: const Duration(seconds: 1));
    addTearDown(entrance.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: StillPicture(
          after: entrance,
          child: const ColoredBox(color: Colors.red),
        ),
      ),
    );
    await rest(tester);
    expect(taken(tester), isFalse, reason: 'it has not even begun');
    entrance.forward();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1010));
    expect((entrance.isCompleted, taken(tester)), (true, false));
    await rest(tester);
    expect(taken(tester), isTrue);
    entrance.forward(from: 0);
    expect(taken(tester), isFalse, reason: 'it moves again');
    await tester.pumpAndSettle();
  });

  testWidgets('no picture is taken before all that belongs on it is there', (tester) async {
    final late = _Late();
    final image = (await tester.runAsync(() => createTestImage(width: 4, height: 4)))!;
    await tester.pumpWidget(
      MaterialApp(
        home: StillPicture(
          child: Row(
            children: [
              const Text('x'),
              Image(image: late, width: 20, height: 20),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await rest(tester);
      expect(taken(tester), isFalse);
    }
    late.comes(image);
    // One frame for it to arrive, one for it to be drawn.
    await tester.pump();
    await tester.pump();
    await rest(tester);
    expect(taken(tester), isTrue);
  });

  testWidgets('it is as sharp as it is seen, turned and zoomed too, and nothing is different for what is on it', (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late double within;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: FittedBox(
              child: Transform.rotate(
                angle: .7,
                child: SizedBox.square(
                  dimension: 800,
                  child: StillPicture(
                    zoom: 1.5,
                    child: Builder(
                      builder: (context) {
                        within = MediaQuery.devicePixelRatioOf(context);
                        return const ColoredBox(color: Colors.red);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await rest(tester);
    expect(sharp(tester), closeTo(3 * 200 / 800 * 1.5, 1e-6));
    expect(within, 3);
    // Another window: drawn first, then taken as big as it is now.
    tester.view.physicalSize = const Size(450, 2400);
    await tester.pump();
    expect(taken(tester), isFalse);
    await rest(tester);
    expect(taken(tester), isTrue);
    expect(sharp(tester), closeTo(3 * 150 / 800 * 1.5, 1e-6));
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

  for (final (what, size, thing) in [
    ('the logo', const Size(308, 195), const GameLogo(width: 308)),
    (
      'the wheel',
      const Size(384, 523),
      WheelRing(
        width: 384,
        motion: WheelMotion()..turned = .3,
        pictures: [for (var i = 0; i < 8; i++) const GameIcon(emoji: '', asset: GameArt.duel, size: WheelRing.pictureSize / 1.2)],
      ),
    ),
  ]) {
    testWidgets('$what looks the same as a picture', (tester) async {
      final whole = GlobalKey();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true, size: Size(800, 600), devicePixelRatio: 3),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: RepaintBoundary(
                key: whole,
                child: SizedBox.fromSize(size: size, child: thing),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      Future<Uint8List> look() async => (await tester.runAsync(() async {
        final image = await (whole.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
        return (await image.toByteData())!.buffer.asUint8List();
      }))!;
      expect(taken(tester), isFalse);
      final drawn = await look();
      await rest(tester);
      expect(taken(tester), isTrue);
      final still = await look(), wide = (size.width * 3).round();
      expect(drawn.any((b) => b != 0), isTrue);
      expect(apart(drawn, still, wide), inInclusiveRange(0.0001, 14), reason: 'the same, but not drawn the same way');
    });
  }
}
