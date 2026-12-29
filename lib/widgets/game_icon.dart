import 'package:flutter/material.dart';

import '../content/items.dart';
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

  static const _awards = 'assets/images/awards';
  static const crown = '$_awards/award_crown.png';
  static const trophy = '$_awards/award_trophy.png';
  static const star = '$_awards/award_star.png';
  static const lightning = '$_awards/award_lightning.png';
  static const gift = '$_awards/award_gift.png';

  /// Gold, silver and bronze medals for ranks 1–3; null for the rest.
  static String? medal(int rank) => rank >= 1 && rank <= 3 ? '$_awards/medal_$rank.png' : null;

  static const who = '$_rounds/round_who.webp';

  /// The big pictures, three wide to two high: for the poster of a round and
  /// its tile in the setup.
  static const _covers = 'assets/images/covers';
  static const whoCover = '$_covers/cover_who.webp';
  static const actCover = '$_covers/cover_act.webp';
  static const proverbCover = '$_covers/cover_proverb.webp';
  static const triviaCover = '$_covers/cover_trivia.webp';
  static const fingersCover = '$_covers/cover_fingers.webp';
  static const dialectCover = '$_covers/cover_dialect.webp';
  static const wheelCover = '$_covers/cover_wheel.webp';
  static const duelCover = '$_covers/cover_duel.webp';

  /// Things on the stage, big and sharp: made for sizes the small icons above
  /// are too soft for.
  static const _objects = 'assets/images/objects';
  static const chest = '$_objects/obj_chest.webp';

  /// The same chest in two, to open it: one on top of the other, box last.
  static const chestLid = '$_objects/obj_chest_lid.webp';
  static const chestBox = '$_objects/obj_chest_box.webp';
  static const cards = '$_objects/obj_cards.webp';
  static const chat = '$_objects/obj_chat.webp';
  static const brain = '$_objects/obj_brain.webp';
  static const bulb = '$_objects/obj_bulb.webp';
  static const hourglass = '$_objects/obj_hourglass.webp';
  static const bigTrophy = '$_objects/obj_trophy.webp';
  static const bigCrown = '$_objects/obj_crown.webp';

  /// Out of the things that حربوق hides in his pictures.
  static const drum = 'assets/images/harbouq/eye/eye_drum.webp';
  static const finjan = 'assets/images/harbouq/eye/eye_finjan.webp';
  static const alarm = 'assets/images/harbouq/eye/eye_alarm_clock.webp';
  static const magnifier = 'assets/images/harbouq/eye/eye_magnifier.webp';
  static const topHat = 'assets/images/harbouq/eye/eye_top_hat.webp';
  static const key = 'assets/images/harbouq/eye/eye_old_key.webp';
  static const bigWheel = '$_objects/obj_wheel.webp';

  /// The parts of عجلة الحكم, and the scroll that its dare is written on.
  static const _wheel = 'assets/images/wheel';
  static const wheelFrame = '$_wheel/wheel_frame.webp';
  static const wheelPointer = '$_wheel/wheel_pointer.webp';
  static const wheelMedal = '$_wheel/wheel_medal.webp';
  static const wheelSeal = '$_wheel/wheel_seal.webp';
  static const scrollTop = '$_wheel/scroll_top.webp';
  static const scrollPaper = '$_wheel/scroll_paper.webp';
  static const scrollBottom = '$_wheel/scroll_bottom.webp';

  /// A phone, lit up.
  static const phone = '$_wheel/dare_phone.webp';

  /// The picture of a kind of dares; null when the game doesn't know it.
  static String? dare(String? kind) => DareItem.kinds.containsKey(kind) ? '$_wheel/dare_$kind.webp' : null;

  static const _ui = 'assets/images/ui';
  static const lanternFrame = '$_ui/frame_lantern.webp';
  static const confettiBurst = '$_ui/confetti_burst.webp';

  /// The name of the game as on its icon, see [GameLogo].
  static const logoWord = '$_ui/logo_word.webp';
  static const logoCrown = '$_ui/logo_crown.webp';

  /// سلّوم from head to toe, with open arms.
  static const welcome = 'assets/images/salloum/salloum_welcome.webp';
}

extension OnlineRoundArt on OnlineRound {
  String? get art => switch (this) {
    OnlineRound.trivia => GameArt.trivia,
    OnlineRound.who => GameArt.who,
    OnlineRound.proverb => GameArt.proverb,
    OnlineRound.act => GameArt.act,
    OnlineRound.mystery => GameArt.mystery,
  };

  /// Its big picture, where there is one yet.
  String? get cover => switch (this) {
    OnlineRound.trivia => GameArt.triviaCover,
    OnlineRound.who => GameArt.whoCover,
    OnlineRound.proverb => GameArt.proverbCover,
    OnlineRound.act => GameArt.actCover,
    OnlineRound.mystery => null,
  };
}
