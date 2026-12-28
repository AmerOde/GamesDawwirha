import 'package:flutter/widgets.dart';

import '../../../core/numbers.dart';
import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'act_lines.dart';
import 'act_turn_view.dart';

/// مثّلها: the phone on the forehead, and the others act the word out.
class ActRound extends RoundSpec {
  const ActRound();

  @override
  String get art => GameArt.act;

  @override
  String get cover => GameArt.actCover;

  @override
  GameScene get scene => GameScene.camp;

  @override
  List<String> get intro => ActLines.intro;

  @override
  List<String> rules(GameState game) => [
    'اللي معه الجوال يحطه على جبينه',
    'الباقين يمثّلون الكلمة بدون ما يقولونها',
    'ميّل لتحت = صح  •  لفوق = تخطّي',
    '${PartyNumbers.actSeconds} ثانية، وكل كلمة بـ${PartyNumbers.actPoints * game.multiplier}',
    '🎲 بعض الأدوار فيها تحدّي: الكلمة بـ${PartyNumbers.twistPoints * game.multiplier}',
  ];

  @override
  Widget view(GameState game, {Key? key}) => ActTurnView(key: key, game: game);
}
