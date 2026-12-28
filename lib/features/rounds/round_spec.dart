import 'package:flutter/widgets.dart';

import '../../game/game_controller.dart';
import '../../widgets/background_theme.dart';

/// How a round looks and how سلّوم presents it. The rest of a round is what
/// the engine plans by (its name, its content, who can play it), which is in
/// [RoundType], and its points, which are in core/numbers.dart.
abstract class RoundSpec {
  const RoundSpec();

  /// Its small picture, for icons.
  String get art;

  /// Its big one: on the poster of its intro, and to pick it by in the setup.
  String get cover;

  /// Where it is played. The intro, the hand-offs and the turns all share it,
  /// so the place never changes in the middle of a round.
  GameScene get scene;

  /// What سلّوم says when he presents it.
  List<String> get intro;

  /// Its rules on the intro of a round of [game]: with the points of the last
  /// round when it is the last, and in other words for a player alone.
  List<String> rules(GameState game);

  /// Its screen: one player's turn, or a round of the whole group.
  Widget view(GameState game, {Key? key});
}
