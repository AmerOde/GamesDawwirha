import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import '../game/game_controller.dart' show Standing;
import 'fill_bar.dart';
import 'game_icon.dart';
import 'juice.dart';
import 'medal.dart';
import 'player_avatar.dart';
import 'slab.dart';

/// Someone's place on a scoreboard: their rank, their face, and a bar that is
/// as long as their part of the best score.
class ScoreBar extends StatelessWidget {
  const ScoreBar({
    super.key,
    required this.rank,
    required this.emoji,
    this.avatar,
    required this.name,
    required this.color,
    required this.score,
    required this.fraction,
    required this.leader,
    required this.delay,
    required this.from,
    required this.climbed,
  });

  /// At the end, when nothing changes any more: [who] with their part of the
  /// [best] score.
  ScoreBar.done(Standing who, {Key? key, required int rank, required int best})
    : this(
        key: key,
        rank: rank,
        emoji: who.emoji,
        avatar: who.avatar,
        name: who.label,
        color: who.color,
        score: who.score,
        fraction: best <= 0 ? 0 : who.score / best,
        leader: rank == 1 && who.score > 0,
        delay: 0,
        from: who.score,
        climbed: false,
      );
  final int rank;

  /// The score at the last scoreboard: the number rolls up from here.
  final int from;

  /// Moved up the table since the last scoreboard.
  final bool climbed;
  final String emoji, name;
  final String? avatar;
  final Color color;
  final int score;

  /// Of the best score.
  final double fraction;
  final bool leader;

  /// When the numbers begin to roll, in milliseconds.
  final int delay;

  @override
  Widget build(BuildContext context) {
    final bar = Slab(
      look: leader ? SlabLook.violet : SlabLook.night,
      radius: 22,
      rim: leader ? AppColors.gold : null,
      wide: leader ? 2.6 : 1.8,
      padding: const EdgeInsets.fromLTRB(10, 3, 10, 5),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GameArt.medal(rank) == null
                  ? Medal.text('$rank', size: 30, look: SlabLook.off)
                  : GameIcon(emoji: '🏅', asset: GameArt.medal(rank), size: 28),
            ),
          ),
          // The leader wears a bouncing crown.
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: 42),
              if (leader)
                Positioned(
                  top: -22,
                  child: const GameIcon(emoji: '👑', asset: GameArt.crown, size: 26)
                      .animate(delay: (900 + delay).ms)
                      .scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 800.ms)
                      .then()
                      .animate(onPlay: (c) => c.repeat(reverse: true))
                      .moveY(begin: 0, end: -4, duration: 700.ms, curve: Curves.easeInOut),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(name, style: AppText.big.copyWith(fontSize: 21, height: 1.25)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (climbed)
                      const Icon(
                        Icons.arrow_upward_rounded,
                        color: AppColors.turquoise,
                        size: 18,
                      ).animate(delay: (1000 + delay).ms).fadeIn().moveY(begin: 10, curve: Curves.easeOutBack),
                    if (score > from)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 7),
                        child: Slab(
                          look: SlabLook.right,
                          radius: 11,
                          depth: 2,
                          shadow: false,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            '+${score - from}',
                            textDirection: TextDirection.ltr,
                            style: AppText.big.copyWith(color: Colors.white, fontSize: 15, height: 1.25),
                          ),
                        ),
                      ).animate(delay: (300 + delay).ms).fadeIn().scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 700.ms),
                    CountUp(
                      value: score,
                      from: from,
                      delay: Duration(milliseconds: 250 + delay),
                      style: AppText.big.copyWith(fontSize: 24, color: leader ? AppColors.gold : AppColors.cream),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                // The bar grows to its share of the leader's score.
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction.clamp(0, 1)),
                  duration: Duration(milliseconds: 900 + delay),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => FillBar(v, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // The leader's row catches the light now and then.
    return leader ? ShineSweep(every: const Duration(milliseconds: 4000), child: bar) : bar;
  }
}
