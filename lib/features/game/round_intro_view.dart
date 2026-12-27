import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../../widgets/round_progress.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/registry.dart';

/// "الجولة 2 من 5": سلّوم presents the round and its rules.
class RoundIntroView extends ConsumerStatefulWidget {
  const RoundIntroView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<RoundIntroView> createState() => _RoundIntroViewState();
}

class _RoundIntroViewState extends ConsumerState<RoundIntroView> {
  late final _spec = widget.game.round.spec;
  late final _line = HostLines.pick(widget.game.multiplier > 1 ? HostLines.lastRound : _spec.intro);

  @override
  void initState() {
    super.initState();
    Sfx.instance.play(Sound.drumroll);
    // The title lands with a thump you can feel.
    Future<void>.delayed(const Duration(milliseconds: 520), () {
      if (!mounted) return;
      Sfx.instance
        ..play(Sound.slam)
        ..heavy();
    });
  }

  @override
  void dispose() {
    Sfx.instance.stop(Sound.drumroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return NightBackground(
      scene: _spec.scene,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              SizedBox(height: fitted(context, 10, 24)),
              RoundProgress(current: g.roundIndex, total: g.roundCount).animate().fadeIn().slideY(begin: -.5),
              Expanded(
                child: Middle(
                  children: [
                    // The round's icon on turning light rays, then its name slams in.
                    SizedBox.square(
                      dimension: 150,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          OverflowBox(
                            maxWidth: 340,
                            maxHeight: 340,
                            child: SunRays(size: 340, color: g.multiplier > 1 ? AppColors.orange : AppColors.gold),
                          ).animate().fadeIn(duration: 600.ms).scale(begin: const Offset(.3, .3), curve: Curves.easeOutCubic, duration: 700.ms),
                          GameIcon(emoji: g.round.emoji, asset: _spec.art, size: 96)
                              .animate()
                              .scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms)
                              .then()
                              .shake(hz: 3, rotation: .06, duration: 500.ms)
                              .then()
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .moveY(begin: 0, end: -6, duration: 1300.ms, curve: Curves.easeInOut),
                        ],
                      ),
                    ),
                    Text(
                          g.round.label,
                          style: AppText.logo.copyWith(
                            fontSize: 60,
                            color: AppColors.gold,
                            shadows: const [
                              Shadow(color: Color(0xFF7A4A00), offset: Offset(0, 4)),
                              Shadow(color: Colors.black54, blurRadius: 16),
                            ],
                          ),
                        )
                        .animate(delay: 250.ms)
                        .fadeIn(duration: 120.ms)
                        .scale(begin: const Offset(2.6, 2.6), curve: Curves.easeInCubic, duration: 270.ms)
                        .then()
                        .shake(hz: 5, offset: const Offset(0, 4), duration: 260.ms)
                        .then(delay: 300.ms)
                        .shimmer(duration: 1100.ms, color: Colors.white70),
                    if (g.multiplier > 1)
                      Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(18)),
                            child: Text('🔥 الجولة الأخيرة: كل النقاط دبل', style: AppText.button.copyWith(fontSize: 20, color: Colors.white)),
                          )
                          .animate(delay: 500.ms)
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms)
                          .then()
                          .shimmer(duration: 1200.ms, color: AppColors.gold),
                    const SizedBox(height: 18),
                    for (final (i, r) in _spec.rules(g.multiplier, alone: g.roster.length == 1).indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.star_rounded, color: AppColors.turquoise, size: 22),
                            const SizedBox(width: 6),
                            Flexible(child: Text(r, style: AppText.body.copyWith(fontSize: 19))),
                          ],
                        ),
                      ).animate(delay: (500 + 120 * i).ms).fadeIn().slideX(begin: .2),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Salloum(mood: HostMood.announcing, size: fitted(context, 84, 100)),
                  const SizedBox(width: 6),
                  Expanded(child: SpeechBubble(text: _line, maxWidth: 400)),
                ],
              ).animate(delay: 700.ms).fadeIn().slideY(begin: .3),
              SizedBox(height: fitted(context, 8, 14)),
              BigButton(label: 'يلا!', icon: Icons.play_arrow_rounded, shine: true, onPressed: () => ref.read(gameProvider.notifier).beginRound()),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}
