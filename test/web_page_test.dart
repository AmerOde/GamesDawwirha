// The page a browser opens (web/index.html) asks for the files of the start
// before the game does. One that is not there, or not asked for, is only slow:
// nobody would notice.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/remote_control.dart';
import 'package:majlis/features/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phone.dart';

void main() {
  final page = File('web/index.html').readAsStringSync();

  /// The files in the list that has [one] of them.
  List<String> list(String one) => [
    for (final l in RegExp(r'\[([^\[\]]*)\]\.forEach').allMatches(page).map((m) => m[1]!))
      if (l.contains(one))
        for (final m in RegExp("'([^']+)'").allMatches(l)) m[1]!,
  ];

  test('every file it asks for ahead is in the game', () {
    final fonts = list('Lalezar').where((f) => f.startsWith('assets/')), pictures = list('logo_word').map((f) => 'assets/images/$f');
    expect([...fonts, ...pictures].where((f) => !File(f).existsSync()), isEmpty);
    expect(pictures.length, greaterThan(10));
  });

  test('it asks for all the fonts the first picture waits for', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final fonts = {for (final m in RegExp(r'- asset: (assets/fonts/\S+)').allMatches(pubspec)) m[1]!};
    expect(fonts, isNotEmpty);
    expect(fonts.difference(list('Lalezar').toSet()), isEmpty);
  });

  testWidgets('it asks for every picture of the entrance', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final box = ProviderContainer(overrides: [remoteStoreProvider.overrideWithValue(RemoteStore.memory())]);
    await Phone(tester).use(box, const HomeScreen(), () async {
      final shown = <String>{
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          if (image.image case ResizeImage(imageProvider: AssetImage(:final assetName)) || AssetImage(:final assetName)) assetName,
      };
      expect(shown.length, greaterThan(10));
      // The three cards further down come up last.
      shown.removeWhere((f) => f.contains('round_daily') || f.contains('harbouq') || f.contains('salloum_cool'));
      expect(shown.difference({for (final f in list('logo_word')) 'assets/images/$f'}), isEmpty);
    });
  });
}
