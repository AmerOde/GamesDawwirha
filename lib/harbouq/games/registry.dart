import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import 'liar.dart';

/// The games that run on the shared engine. القضية الغامضة keeps its own
/// screens (the case files), so it is not listed here.
const Map<HarbouqGame, GameSpec> gameSpecs = {HarbouqGame.liar: LiarSpec()};

/// Whether [g] can be played yet.
bool isPlayable(HarbouqGame g) => g == HarbouqGame.mystery || gameSpecs.containsKey(g);
