import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A whole game played by a script and written down: what was dealt and every
/// point, one line per step. The next version of the app has to deal and score
/// the same game the same way, so a change that should not touch the game can
/// be checked against the version before it.
class Recording {
  Recording(this.name);
  final String name;
  final lines = <String>[];

  void add(String line) => lines.add(line);

  /// Two recordings with the same mark are the same, line by line (FNV-1a).
  String get mark {
    var h = 0xcbf29ce484222325;
    for (final c in lines.join('\n').codeUnits) {
      h = (h ^ c) * 0x100000001b3;
    }
    return [h >>> 32, h & 0xffffffff].map((x) => x.toRadixString(16).padLeft(8, '0')).join();
  }
}

const _saved = 'test/recordings/saved';

/// Compares [games] with the ones saved in `saved/<file>.txt`: a line per game
/// with its mark and how it ended. The games named in [whole] are also kept in
/// full, to see what a difference is about.
///
/// When the game itself is meant to change (a new rule, other points):
/// `flutter test --update-goldens test/recordings`, and look at what `git diff`
/// says about the full ones. To see every game in full, run it before and after
/// the change with the environment variable RECORDINGS_OUT set to a folder.
void matchSaved(String file, List<Recording> games, {Set<String> whole = const {}}) {
  expect(games.map((g) => g.name).toSet(), hasLength(games.length), reason: 'every game has its own name');
  expect(games.map((g) => g.name), containsAll(whole));

  final out = Platform.environment['RECORDINGS_OUT'];
  if (out != null) {
    for (final g in games) {
      File('$out/$file/${g.name}.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('${g.lines.join('\n')}\n');
    }
  }

  final short = [for (final g in games) '${g.name}  ${g.mark}  ${g.lines.last}'];
  if (autoUpdateGoldenFiles) {
    _write(file, short);
    for (final g in games.where((g) => whole.contains(g.name))) {
      _write('${file}_${g.name}', g.lines);
    }
    return;
  }
  // The full ones first: their first different line says the most.
  for (final g in games.where((g) => whole.contains(g.name))) {
    _same('${file}_${g.name}', g.lines);
  }
  _same(file, short);
}

void _write(String name, List<String> lines) => File('$_saved/$name.txt')
  ..createSync(recursive: true)
  ..writeAsStringSync('${lines.join('\n')}\n');

void _same(String name, List<String> now) {
  final before = File('$_saved/$name.txt').readAsStringSync().replaceAll('\r\n', '\n').trimRight().split('\n');
  for (var i = 0; i < now.length && i < before.length; i++) {
    expect(now[i], before[i], reason: '$name, line ${i + 1}: the game is no longer the same');
  }
  expect(now.length, before.length, reason: '$name: the game is no longer as long');
}
