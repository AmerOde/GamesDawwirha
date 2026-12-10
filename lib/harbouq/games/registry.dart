import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import 'genius.dart';
import 'liar.dart';
import 'trick.dart';

/// The games that run on the shared engine. القضية الغامضة keeps its own
/// screens (the case files), so it is not listed here.
const Map<HarbouqGame, GameSpec> gameSpecs = {
  HarbouqGame.liar: LiarSpec(),
  HarbouqGame.trick: TrickSpec(),
  HarbouqGame.genius: GeniusSpec(),
};

/// Whether [g] can be played yet.
bool isPlayable(HarbouqGame g) => g == HarbouqGame.mystery || gameSpecs.containsKey(g);
