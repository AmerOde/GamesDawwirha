import 'package:flutter/widgets.dart';

import '../../../game/game_controller.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/game_icon.dart';
import '../round_spec.dart';
import 'wheel_lines.dart';
import 'wheel_view.dart';

/// عجلة الحكم: between rounds, the one with the fewest points spins for a
/// dare. It is never a round of its own, so it has no intro and no rules.
class WheelRound extends RoundSpec {
  const WheelRound();

  @override
  String get art => GameArt.wheel;

  @override
  GameScene get scene => GameScene.camp;

  @override
  List<String> get intro => WheelLines.intro;

  @override
  List<String> rules(int times, {bool alone = false}) => const [];

  @override
  Widget view(GameState game, {Key? key}) => WheelView(key: key, game: game);
}
