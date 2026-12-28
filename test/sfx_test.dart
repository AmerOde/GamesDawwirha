import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/core/sfx.dart';

void main() {
  test('every sound has a file, in the one format that all phones and browsers can read', () {
    expect(Sfx.files.keys, unorderedEquals(Sound.values));
    expect(Sfx.files.values.toSet(), hasLength(Sound.values.length));
    for (final file in Sfx.files.values) {
      final wav = File('assets/sfx/$file.wav').readAsBytesSync(), head = ByteData.sublistView(wav);
      expect((String.fromCharCodes(wav, 0, 4), String.fromCharCodes(wav, 8, 12)), ('RIFF', 'WAVE'), reason: file);
      // Plain samples of 16 bits, nothing compressed.
      expect((head.getUint16(20, Endian.little), head.getUint16(34, Endian.little)), (1, 16), reason: file);
    }
  });

  testWidgets('a sound that is not there yet breaks nothing', (tester) async {
    for (final s in Sound.values) {
      Sfx.instance
        ..play(s)
        ..stop(s);
    }
    await tester.pump(const Duration(seconds: 1));
  });
}
