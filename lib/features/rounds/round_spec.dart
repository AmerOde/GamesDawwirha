import 'package:flutter/widgets.dart';

import '../../game/game_controller.dart';
import '../../widgets/background_theme.dart';

/// How a round looks and how سلّوم presents it. The rest of a round is what
/// the engine plans by (its name, its content, who can play it), which is in
/// [RoundType], and its points, which are in core/numbers.dart.
abstract class RoundSpec {
  const RoundSpec();

  /// Its picture under assets/images/. Without one its emoji is shown.
  String? get art;

  /// Where it is played. The intro, the hand-offs and the turns all share it,
  /// so the place never changes in the middle of a round.
  GameScene get scene;

  /// What سلّوم says when he presents it.
  List<String> get intro;

  /// Its rules on the intro. The points in them are [times] as many, so that
  /// they match the last round's banner; [alone] is for a single player.
  List<String> rules(int times, {bool alone = false});

  /// Its screen: one player's turn, or a round of the whole group.
  Widget view(GameState game, {Key? key});
}
