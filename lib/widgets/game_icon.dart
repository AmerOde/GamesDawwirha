import 'package:flutter/material.dart';

import '../content/items.dart';
import '../online/room_state.dart';

/// A round, award or feature icon: the artwork from `assets/images/` when
/// there is one, otherwise the emoji it replaces. [size] matches the emoji's
/// font size, so swapping one for the other keeps the layout.
class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.emoji, this.asset, required this.size, this.light = 1});

  final String emoji;
  final String? asset;
  final double size;

  /// Less for what can't be had.
  final double light;

  /// The picture of an icon of this [size], read no bigger than it is shown.
  static ImageProvider picture(BuildContext context, String asset, double size) =>
      ResizeImage.resizeIfNeeded((size * 1.2 * MediaQuery.devicePixelRatioOf(context)).round(), null, AssetImage(asset));

  @override
  Widget build(BuildContext context) {
    final fallback = Text(emoji, style: TextStyle(fontSize: size));
    if (asset == null) return fallback;
    final box = size * 1.2;
    return Image(
      image: picture(context, asset!, size),
      width: box,
      height: box,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      opacity: light < 1 ? AlwaysStoppedAnimation(light) : null,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

/// Artwork paths, kept in one place so screens don't spell file names.
abstract final class GameArt {
  static const _rounds = 'assets/images/rounds';
  static const act = '$_rounds/round_act.webp';
  static const proverb = '$_rounds/round_proverb.webp';
  static const trivia = '$_rounds/round_trivia.webp';
  static const fingers = '$_rounds/round_fingers.webp';
  static const wheel = '$_rounds/round_wheel.webp';
  static const duel = '$_rounds/round_duel.webp';
  static const bet = '$_rounds/round_bet.webp';
  static const mystery = '$_rounds/round_case.webp';
  static const daily = '$_rounds/round_daily.webp';

  static const _awards = 'assets/images/awards';
  static const crown = '$_awards/award_crown.webp';
  static const trophy = '$_awards/award_trophy.webp';
  static const star = '$_awards/award_star.webp';
  static const lightning = '$_awards/award_lightning.webp';
  static const gift = '$_awards/award_gift.webp';

  static const goldMedal = '$_awards/medal_1.webp';
  static const silverMedal = '$_awards/medal_2.webp';

  /// Gold, silver and bronze medals for ranks 1–3; null for the rest.
  static String? medal(int rank) => rank >= 1 && rank <= 3 ? '$_awards/medal_$rank.webp' : null;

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
