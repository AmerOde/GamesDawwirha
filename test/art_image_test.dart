// Pictures are read as big as they are seen: the small ones from small files,
// and those of the next screen before it opens.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/widgets/ahead.dart';
import 'package:majlis/widgets/art_image.dart';
import 'package:majlis/widgets/game_icon.dart';
import 'package:majlis/widgets/night_background.dart';

/// A picture that comes when it is told to.
class _Late extends ImageProvider<_Late> {
  _Late(this.name, this.asked);
  final String name;
  final List<String> asked;
  final _here = Completer<ImageInfo>();

  void comes(ui.Image image) => _here.complete(ImageInfo(image: image));

  @override
  Future<_Late> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Late key, ImageDecoderCallback decode) {
    asked.add(name);
    return OneFrameImageStreamCompleter(_here.future);
  }
}

void main() {
  Future<ui.Image> read(String path) async => (await (await ui.instantiateImageCodec(await File(path).readAsBytes())).getNextFrame()).image;

  /// How wide and high a picture is. Only its first bytes are looked at: to
  /// unpack all of them takes longer than a test has on a busy computer.
  Future<(int, int)> sizeOf(String path) async {
    final bytes = await ui.ImmutableBuffer.fromUint8List(await File(path).readAsBytes());
    final about = await ui.ImageDescriptor.encoded(bytes);
    final size = (about.width, about.height);
    about.dispose();
    bytes.dispose();
    return size;
  }

  test('every picture that is shown small has its smaller files, in the same shape', () async {
    List<String> pictures(Directory folder) => [for (final f in folder.listSync().whereType<File>()) f.uri.pathSegments.last];
    final folders = Directory('assets/images').listSync(recursive: true).whereType<Directory>();
    for (final (size, files) in [('small', smallArt), ('tiny', tinyArt)]) {
      for (final MapEntry(key: name, value: high) in files.entries) {
        final folder = folders.singleWhere((d) => d.path.replaceAll(r'\', '/').endsWith('/$name')), smaller = Directory('${folder.path}/$size');
        // سلّوم from head to toe is only ever shown big.
        final all = pictures(folder)..remove('salloum_welcome.webp');
        expect(all, isNotEmpty, reason: name);
        expect(pictures(smaller).toSet(), all.toSet(), reason: '$name: run node tool/small_pictures.mjs');
        for (final file in all) {
          final (w, h) = await sizeOf('${folder.path}/$file');
          final (smallW, smallH) = await sizeOf('${smaller.path}/$file');
          expect(smallH, high, reason: '$size $file');
          expect(smallW, closeTo(w / h * high, 1), reason: '$size $file is of another picture');
        }
      }
    }
  });

  test('the smallest file that is sharp enough is taken', () {
    const face = 'assets/images/salloum/salloum_win.webp', small = 'assets/images/salloum/small/salloum_win.webp';
    expect(artOf(face, high: 60), const AssetImage(small), reason: 'there is no tiny one');
    expect(artOf(face, high: 336), const AssetImage(small));
    expect(artOf(face, high: 500), const ResizeImage(AssetImage(face), height: 500));
    // Nobody knows how high it will be.
    expect(artOf(face, wide: 100), const ResizeImage(AssetImage(face), width: 100));

    const avatar = 'assets/images/avatars/avatar_01.webp';
    expect(artOf(avatar, high: 60), const AssetImage('assets/images/avatars/tiny/avatar_01.webp'));
    expect(artOf(avatar, high: 150), const AssetImage('assets/images/avatars/small/avatar_01.webp'));
    expect(smallArtOf(avatar), artOf(avatar, high: 150));
    const game = 'assets/images/harbouq/games/game_memory.webp';
    expect(artOf(game, high: 50), const ResizeImage(AssetImage(game), height: 50), reason: 'there is no small one');
  });

  testWidgets('a picture is as sharp as the screen needs', (tester) async {
    for (final (sharp, file) in [(1.0, 'tiny/obj_bulb'), (2.0, 'tiny/obj_bulb'), (4.0, 'small/obj_bulb')]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(devicePixelRatio: sharp),
          child: const Center(child: ArtImage(GameArt.bulb, height: 50)),
        ),
      );
      expect(tester.widget<Image>(find.byType(Image)).image, AssetImage('assets/images/objects/$file.webp'), reason: '$sharp');
      expect(tester.getSize(find.byType(ArtImage)).height, 50);
    }
  });

  testWidgets('what comes next is read when a screen has come on, one after the other', (tester) async {
    final asked = <String>[],
        pictures = [
          for (final name in ['a', 'b', 'c']) _Late(name, asked),
        ];
    final image = (await tester.runAsync(() => read('assets/images/avatars/small/avatar_01.webp')))!;
    await tester.pumpWidget(
      MaterialApp(
        home: NightBackground(ahead: (_) => pictures, motes: false, child: const SizedBox()),
      ),
    );
    await tester.pump(Ahead.after - const Duration(milliseconds: 10));
    expect(asked, isEmpty);
    await tester.pump(const Duration(milliseconds: 20));
    expect(asked, ['a']);
    await tester.pump(const Duration(seconds: 3));
    expect(asked, ['a'], reason: 'the next one waits for it');
    pictures[0].comes(image.clone());
    await tester.pump();
    await tester.pump();
    expect(asked, ['a', 'b']);

    // Whoever is gone needs no more of them.
    await tester.pumpWidget(const SizedBox());
    pictures[1].comes(image.clone());
    await tester.pump(const Duration(seconds: 1));
    expect(asked, ['a', 'b']);
  });

  group('a picture', () {
    double light(WidgetTester tester) => tester.widget<Image>(find.byType(Image)).opacity!.value;

    testWidgets('that is there is seen at once', (tester) async {
      final picture = _Late('a', []);
      picture.comes((await tester.runAsync(() => read('assets/images/avatars/small/avatar_01.webp')))!);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final ready = precacheImage(picture, tester.element(find.byType(SizedBox)));
      await tester.pump();
      await ready;
      await tester.pumpWidget(MaterialApp(home: SoftImage(picture)));
      expect(light(tester), 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('that comes late does not jump in', (tester) async {
      final picture = _Late('b', []);
      await tester.pumpWidget(MaterialApp(home: SoftImage(picture)));
      await tester.pump(const Duration(seconds: 1));
      expect(light(tester), 0);
      picture.comes((await tester.runAsync(() => read('assets/images/avatars/small/avatar_01.webp')))!);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130));
      expect(light(tester), inExclusiveRange(.3, .7));
      await tester.pump(const Duration(milliseconds: 200));
      expect(light(tester), 1);
    });
  });
}
