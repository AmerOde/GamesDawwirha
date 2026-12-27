import '../../game/models.dart';
import 'act/act_round.dart';
import 'dialect/dialect_round.dart';
import 'fingers/fingers_round.dart';
import 'proverb/proverb_round.dart';
import 'round_spec.dart';
import 'trivia/trivia_round.dart';
import 'wheel/wheel_round.dart';
import 'who/who_round.dart';

/// Every round's [RoundSpec]: a new [RoundType] doesn't compile until it has
/// one here.
extension RoundRegistry on RoundType {
  RoundSpec get spec => switch (this) {
    RoundType.whoAmongUs => const WhoRound(),
    RoundType.actIt => const ActRound(),
    RoundType.proverb => const ProverbRound(),
    RoundType.trivia => const TriviaRound(),
    RoundType.fingers => const FingersRound(),
    RoundType.dialect => const DialectRound(),
    RoundType.wheel => const WheelRound(),
  };
}
