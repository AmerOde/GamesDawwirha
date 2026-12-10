import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import 'connect.dart';
import 'eagle_eye.dart';
import 'genius.dart';
import 'liar.dart';
import 'memory.dart';
import 'missing.dart';
import 'trick.dart';

/// The games that run on the shared engine. القضية الغامضة keeps its own
/// screens (the case files), so it is not listed here.
const Map<HarbouqGame, GameSpec> gameSpecs = {
  HarbouqGame.liar: LiarSpec(),
  HarbouqGame.trick: TrickSpec(),
  HarbouqGame.memory: MemorySpec(),
  HarbouqGame.missing: MissingSpec(),
  HarbouqGame.connect: ConnectSpec(),
  HarbouqGame.eagleEye: EagleEyeSpec(),
  HarbouqGame.genius: GeniusSpec(),
};

/// Whether [g] can be played yet.
bool isPlayable(HarbouqGame g) => g == HarbouqGame.mystery || gameSpecs.containsKey(g);
