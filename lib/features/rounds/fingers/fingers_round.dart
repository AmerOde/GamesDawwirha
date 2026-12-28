import 'package:flutter/widgets.dart';

import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'fingers_lines.dart';
import 'fingers_round_view.dart';

/// حطّ إصبعك: a finger each on one phone, and the steadiest wins.
class FingersRound extends RoundSpec {
  const FingersRound();

  @override
  String get art => GameArt.fingers;

  @override
  String get cover => GameArt.fingersCover;

  @override
  GameScene get scene => GameScene.camp;

  @override
  List<String> get intro => FingersLines.intro;

  @override
  List<String> rules(GameState game) => const [
    'حطّوا الجوال بالنص، وكل واحد يحط إصبع وحدة',
    '⚡ أسرع واحد • 💣 القنبلة • 🍀 إصبع الحظ',
    'سلّوم يشرح كل تحدي قبل لا يبدأ',
    'بعدها قولوا له إصبع مين فاز 👑',
  ];

  @override
  Widget view(GameState game, {Key? key}) => FingersRoundView(key: key, game: game);
}
