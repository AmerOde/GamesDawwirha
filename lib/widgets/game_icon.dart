import 'package:flutter/material.dart';

import '../game/models.dart';
import '../online/room_state.dart';

/// A round, award or feature icon: the artwork from `assets/images/` when
/// there is one, otherwise the emoji it replaces. [size] matches the emoji's
/// font size, so swapping one for the other keeps the layout.
class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.emoji, this.asset, required this.size});

  final String emoji;
  final String? asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Text(emoji, style: TextStyle(fontSize: size));
    if (asset == null) return fallback;
    final box = size * 1.2;
    return Image.asset(
      asset!,
      width: box,
      height: box,
      fit: BoxFit.contain,
      cacheWidth: (box * MediaQuery.devicePixelRatioOf(context)).round(),
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// Artwork paths, kept in one place so screens don't spell file names.
abstract final class GameArt {
  static const _rounds = 'assets/images/rounds';
  static const act = '$_rounds/round_act.png';
  static const proverb = '$_rounds/round_proverb.png';
  static const trivia = '$_rounds/round_trivia.png';
  static const fingers = '$_rounds/round_fingers.png';
  static const wheel = '$_rounds/round_wheel.png';
  static const duel = '$_rounds/round_duel.png';
  static const bet = '$_rounds/round_bet.png';
  static const mystery = '$_rounds/round_case.png';
  static const daily = '$_rounds/round_daily.png';

  static const bgMajlis = 'assets/images/backgrounds/bg_majlis.webp';
  static const bgCourtyard = 'assets/images/backgrounds/bg_courtyard.webp';
  static const bgCamp = 'assets/images/backgrounds/bg_camp.webp';
  static const bgCity = 'assets/images/backgrounds/bg_city.webp';

  static const _awards = 'assets/images/awards';
  static const crown = '$_awards/award_crown.png';
  static const trophy = '$_awards/award_trophy.png';
  static const star = '$_awards/award_star.png';

  /// Gold, silver and bronze medals for ranks 1–3; null for the rest.
  static String? medal(int rank) => rank >= 1 && rank <= 3 ? '$_awards/medal_$rank.png' : null;

  static const who = '$_rounds/round_who.png';
}

extension RoundTypeArt on RoundType {
  String? get art => switch (this) {
    RoundType.whoAmongUs => GameArt.who,
    RoundType.actIt => GameArt.act,
    RoundType.proverb => GameArt.proverb,
    RoundType.trivia => GameArt.trivia,
    RoundType.fingers => GameArt.fingers,
    RoundType.wheel => GameArt.wheel,
  };
}

extension OnlineRoundArt on OnlineRound {
  String? get art => switch (this) {
    OnlineRound.trivia => GameArt.trivia,
    OnlineRound.who => GameArt.who,
    OnlineRound.proverb => GameArt.proverb,
    OnlineRound.act => GameArt.act,
    OnlineRound.mystery => GameArt.mystery,
  };
}
