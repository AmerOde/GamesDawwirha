import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/harbouq/games/eagle_eye.dart';

void main() {
  test('every drawn عين الصقر thing has its picture', () {
    for (final name in eyeArt.values.toSet()) {
      expect(File('assets/images/harbouq/eye/eye_$name.webp').existsSync(), isTrue, reason: name);
    }
  });
}
