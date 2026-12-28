import 'package:flutter/widgets.dart';

import '../../../core/numbers.dart';
import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'who_lines.dart';
import 'who_round_view.dart';

/// مين فينا؟: everyone votes in secret for one of them.
class WhoRound extends RoundSpec {
  const WhoRound();

  @override
  String get art => GameArt.who;

  @override
  String get cover => GameArt.whoCover;

  @override
  GameScene get scene => GameScene.camp;

  @override
  List<String> get intro => WhoLines.intro;

  @override
  List<String> rules(GameState game) => [
    'سؤال للكل، والجوال يلفّ للتصويت',
    'كل واحد يصوّت سرّاً لواحد من القعدة',
    'اللي يصوّت مع الأغلبية ياخذ ${PartyNumbers.whoPoints * game.multiplier}',
  ];

  @override
  Widget view(GameState game, {Key? key}) => WhoRoundView(key: key, game: game);
}
