import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/night_background.dart';
import '../../widgets/round_poster.dart';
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
                    RoundPoster(
                      title: g.round.label,
                      cover: _spec.cover,
                      art: _spec.art,
                      emoji: g.round.emoji,
                      rays: g.multiplier > 1 ? AppColors.orange : AppColors.gold,
                    ),
                    if (g.multiplier > 1)
                      Container(
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(18)),
                            child: Text('🔥 الجولة الأخيرة: كل النقاط دبل', style: AppText.button.copyWith(fontSize: 20, color: Colors.white)),
                          )
                          .animate(delay: (RoundPoster.named + 120).ms)
                          .fadeIn(duration: 100.ms)
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms)
                          .then()
                          .shimmer(duration: 1200.ms, color: AppColors.gold),
                    const SizedBox(height: 14),
                    for (final (i, r) in _spec.rules(g).indexed)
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
                      ).animate(delay: (RoundPoster.named + 120 * (i + 1)).ms).fadeIn().slideX(begin: .2),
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
              ).animate(delay: RoundPoster.named.ms).fadeIn().slideY(begin: .3),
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
