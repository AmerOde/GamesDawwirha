// In a browser, a sign that none of the game's own fonts has is fetched from
// the net while people play, and every text is set anew for it.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The signs a font has: its table "cmap".
Set<int> signsOf(String font) {
  final b = ByteData.sublistView(File('assets/fonts/$font.ttf').readAsBytesSync());
  int u16(int at) => b.getUint16(at);
  int u32(int at) => b.getUint32(at);
  final at = [
    for (var i = 0; i < u16(4); i++)
      if (u32(12 + i * 16) == 0x636d6170) u32(20 + i * 16),
  ].single;
  final signs = <int>{};
  for (var i = 0; i < u16(at + 2); i++) {
    final t = at + u32(at + 8 + i * 8);
    if (u16(t) == 12) {
      for (var g = t + 16; g < t + 16 + u32(t + 12) * 12; g += 12) {
        for (var c = u32(g); c <= u32(g + 4); c++) {
          signs.add(c);
        }
      }
    } else if (u16(t) == 4) {
      final n = u16(t + 6);
      for (var k = 0; k < n; k += 2) {
        final last = u16(t + 14 + k), first = u16(t + 16 + n + k), delta = u16(t + 16 + 2 * n + k), range = u16(t + 16 + 3 * n + k);
        for (var c = first; c <= last && c < 0xffff; c++) {
          final glyph = range == 0 ? c + delta : u16(t + 16 + 3 * n + k + range + (c - first) * 2);
          if (glyph & 0xffff != 0) signs.add(c);
        }
      }
    }
  }
  return signs;
}

void main() {
  test('every sign the game writes is in one of its own fonts', () {
    // The last two that are asked for one, whatever the text is written in.
    final ours = signsOf('Lalezar-Regular').union(signsOf('Emoji'));
    final missing = <String, Set<String>>{};
    for (final (dir, kind) in [('lib', '.dart'), ('assets/content', '.json')]) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
        final name = f.path.replaceAll(r'\', '/');
        if (!name.endsWith(kind) || name.startsWith('lib/admin/')) continue;
        final text = f
            .readAsStringSync()
            .replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '')
            .replaceAllMapped(RegExp(r'\\u([0-9a-fA-F]{4})'), (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)));
        for (final c in text.runes) {
          final part = c >= 0x1F3FB && c <= 0x1F3FF || c >= 0x1F1E6 && c <= 0x1F1FF; // of a sign that has a picture
          // The arrow is in messages that are sent, not on a screen.
          if (c < 0xA0 || c == 0x2190 || part || ours.contains(c)) continue;
          missing.putIfAbsent('${String.fromCharCode(c)} U+${c.toRadixString(16).toUpperCase()}', () => {}).add(name);
        }
      }
    }
    expect(missing, isEmpty, reason: 'An emoji? tool/emoji_font.mjs says how it gets into assets/fonts/Emoji.ttf');
  });

  test('each has an empty place to wait in', () => expect(signsOf('EmojiGaps'), signsOf('Emoji')));
}
