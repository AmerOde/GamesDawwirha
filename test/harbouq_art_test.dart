import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/harbouq/harbouq_game.dart';
import 'package:majlis/harbouq/host/harbouq.dart';
import 'package:majlis/harbouq/road/road.dart';
import 'package:majlis/harbouq/scene/prop.dart';
import 'package:majlis/harbouq/suspects.dart';

/// The pictures of عالم حربوق: there is one for everything in it, and nothing
/// is taken along that is not used.
void main() {
  Set<String> filesIn(String folder) => {for (final f in Directory(folder).listSync().whereType<File>()) f.path.replaceAll(r'\', '/')};

  for (final (what, assets) in <(String, List<String>)>[
    ('thing', [for (final p in Prop.values) p.asset]),
    ('game', [for (final g in HarbouqGame.values) g.asset]),
    ('mood of حربوق', [for (final m in HarbouqMood.values) m.asset]),
    ('pose of the masked one', [for (final p in ThiefPose.values) p.asset]),
    ('one of the neighbourhood', [for (final s in Suspect.values) s.asset]),
  ]) {
    test('there is a picture for every $what', () {
      for (final asset in assets) {
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
    });
  }

  test('no cover of a game that is gone is left behind', () {
    expect(filesIn('assets/images/harbouq/games').difference({for (final g in HarbouqGame.values) g.asset}), isEmpty);
  });
}
