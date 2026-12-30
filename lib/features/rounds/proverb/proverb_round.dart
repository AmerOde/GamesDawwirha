import 'package:flutter/widgets.dart';

import '../../../core/numbers.dart';
import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'proverb_lines.dart';
import 'proverb_round_view.dart';

/// كمّل المثل: سلّوم starts a proverb, and the fastest one finishes it.
class ProverbRound extends RoundSpec {
  const ProverbRound();

  @override
  String get art => GameArt.proverb;

  @override
  String get cover => GameArt.proverbCover;

  @override
  GameScene get scene => GameScene.majlis;

  @override
  List<String> get intro => ProverbLines.intro;

  @override
  List<String> rules(GameState game) => [
    'سلّوم يقول أول المثل',
    'أسرع واحد يصرخ بالكمّلة',
    'ماسك الجوال يختار مين سبق: ${PartyNumbers.proverbPoints * game.multiplier} نقطة',
  ];

  @override
  Widget view(GameState game, {Key? key}) => ProverbRoundView(key: key, game: game);
}
