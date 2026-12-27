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

  static const fourChoices = '${PartyNumbers.triviaOptions} خيارات و${PartyNumbers.triviaSeconds} ثانية، والأسرع ياخذ أكثر';

  @override
  String get art => GameArt.trivia;

  @override
  GameScene get scene => GameScene.majlis;

  @override
  List<String> get intro => TriviaLines.intro;

  @override
  List<String> rules(int times, {bool alone = false}) => alone
      ? const ['${PartyNumbers.soloTurns} أسئلة ورا بعض', fourChoices, '⭐ واحد منهم سؤال ذهبي: دبل']
      : const ['كل واحد يجيه سؤال، والجوال يلفّ', fourChoices, '⭐ واحد منكم يجيه السؤال الذهبي: دبل'];

  @override
  Widget view(GameState game, {Key? key}) => TriviaTurnView(key: key, game: game);
}
