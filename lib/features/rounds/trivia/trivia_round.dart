import 'package:flutter/widgets.dart';

import '../../../core/numbers.dart';
import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'trivia_lines.dart';
import 'trivia_turn_view.dart';

/// تحدي المعلومات: a question each, and the faster the answer the better.
class TriviaRound extends RoundSpec {
  const TriviaRound();

  /// «4 خيارات و15 ثانية»
  static String choices(GameState game) => '${PartyNumbers.triviaOptions} خيارات و${game.triviaSeconds} ثانية';

  @override
  String get art => GameArt.trivia;

  @override
  String get cover => GameArt.triviaCover;

  @override
  GameScene get scene => GameScene.majlis;

  @override
  List<String> get intro => TriviaLines.intro;

  @override
  List<String> rules(GameState game) => [
    game.alone ? '${PartyNumbers.soloTurns} أسئلة ورا بعض' : 'كل واحد يجيه سؤال، والجوال يلفّ',
    '${choices(game)}، والأسرع ياخذ أكثر',
    game.alone ? '⭐ واحد منهم سؤال ذهبي: دبل' : '⭐ واحد منكم يجيه السؤال الذهبي: دبل',
  ];

  @override
  Widget view(GameState game, {Key? key}) => TriviaTurnView(key: key, game: game);
}
