import 'package:flutter/widgets.dart';

import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import '../trivia/trivia_round.dart';
import '../trivia/trivia_turn_view.dart';
import 'dialect_lines.dart';

/// تحدي اللهجات: hear a sentence, and say where it is from. It plays like
/// تحدي المعلومات, with a clip for a question.
class DialectRound extends RoundSpec {
  const DialectRound();

  @override
  String get art => GameArt.chat;

  @override
  String get cover => GameArt.dialectCover;

  @override
  GameScene get scene => GameScene.majlis;

  @override
  List<String> get intro => DialectLines.intro;

  static const _silent = '🔇 الجوال صامت؟ الجملة تنكتب بدال ما تنسمع';

  @override
  List<String> rules(GameState game) => [
    game.alone ? 'تسمع جملة بلهجة، وتخمّن من وين' : 'كل واحد يسمع جملة بلهجة، والجوال يلفّ',
    game.alone ? '${TriviaRound.choices(game)}، والأسرع ياخذ أكثر' : 'خمّن من وين: ${TriviaRound.choices(game)}',
    _silent,
  ];

  @override
  Widget view(GameState game, {Key? key}) => TriviaTurnView(key: key, game: game);
}
