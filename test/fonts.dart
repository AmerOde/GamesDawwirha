import 'dart:io';

import 'package:flutter/services.dart';

/// The app's own fonts, so text is as wide in a test as on a phone. The test
/// font's square letters overflow where the real ones don't.
Future<void> loadAppFonts() async {
  const families = {
    'Lalezar': ['Lalezar-Regular.ttf'],
    'Tajawal': ['Tajawal-Medium.ttf', 'Tajawal-Bold.ttf', 'Tajawal-ExtraBold.ttf'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync())));
    }
    await loader.load();
  }
}
