import 'package:flutter/widgets.dart';

import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import 'connect.dart';
import 'eagle_eye.dart';
import 'liar.dart';
import 'memory.dart';
import 'missing.dart';
import 'trick.dart';

/// The games whose challenges تحدي الداهية can borrow, by the `type` written
/// on each of its items.
const Map<String, GameSpec> _borrowed = {
  'liar': LiarSpec(),
  'trick': TrickSpec(),
  'memory': MemorySpec(),
  'missing': MissingSpec(),
  'connect': ConnectSpec(),
  'eagle_eye': EagleEyeSpec(),
};

/// A challenge from another game, kept with the game that draws it.
class GeniusItem extends HarbouqChallenge {
  GeniusItem(this.from, this.inner);

  final GameSpec from;
  final HarbouqChallenge inner;

  @override
  String get id => inner.id;
  @override
  String get explanation => inner.explanation;
  @override
  List<String> get hints => inner.hints;

  /// Everything here is the final test.
  @override
  bool get hard => true;
}

/// تحدي الداهية: questions from every game, three hearts, few hints. The
/// hearts and the hint budget are set on the level and run by the play screen.
class GeniusSpec extends GameSpec<GeniusItem> {
  const GeniusSpec();

  static Iterable<String> get types => _borrowed.keys;

  @override
  HarbouqGame get game => HarbouqGame.genius;

  @override
  GeniusItem parse(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    final spec = _borrowed[type] ?? (throw FormatException('تحدي الداهية: unknown type $type in ${json['id']}'));
    return GeniusItem(spec, spec.parse(json));
  }

  @override
  Widget build(BuildContext context, GeniusItem challenge, ChallengeHandle handle) =>
      challenge.from.build(context, challenge.inner, handle);
}
