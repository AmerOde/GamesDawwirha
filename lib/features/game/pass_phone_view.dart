import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/round_progress.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/registry.dart';

/// "سلّم الجوال لـ…": the hand-off screen between turns.
class PassPhoneView extends ConsumerStatefulWidget {
  const PassPhoneView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<PassPhoneView> createState() => _PassPhoneViewState();
}

class _PassPhoneViewState extends ConsumerState<PassPhoneView> {
  late final _player = widget.game.currentPlayer;
  late final _line = HostLines.pick(HostLines.passPhone, _player.name);

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final team = g.teamOf(_player);
    return NightBackground(
      scene: g.round.spec.scene,
      glow: _player.color,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              const SizedBox(height: 12),
              RoundProgress(current: g.roundIndex, total: g.roundCount),
              const SizedBox(height: 10),
              ScoreStrip(game: g),
              Expanded(
                child: Middle(
                  children: [
                    const Text('سلّم الجوال لـ', style: AppText.big).animate().fadeIn().slideY(begin: -.4),
                    const SizedBox(height: 18),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // The player's own color, shining out behind them.
                        SizedBox.square(
                          dimension: 150,
                          child: OverflowBox(maxWidth: 320, maxHeight: 320, child: SunRays(size: 320, color: _player.color)),
                        ).animate().fadeIn(duration: 500.ms).scale(begin: const Offset(.4, .4), curve: Curves.easeOutCubic, duration: 700.ms),
                        PlayerAvatar(emoji: _player.emoji, avatar: _player.avatar, color: _player.color, size: 150, glow: true)
                            .animate()
                            .scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms)
                            .then()
                            .shake(hz: 3, rotation: .05, duration: 600.ms),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      child: Text(_player.name, style: AppText.logo.copyWith(fontSize: 64, color: _player.color)),
                    ).animate(delay: 250.ms).fadeIn().scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack),
                    if (team != null) InfoChip(text: '${team.emoji} ${team.label}', color: team.color).animate(delay: 400.ms).fadeIn(),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Salloum(mood: HostMood.pointing, size: 104),
                  const SizedBox(width: 8),
                  Expanded(child: SpeechBubble(text: _line)),
                ],
              ).animate(delay: 500.ms).fadeIn().slideX(begin: .2),
              SizedBox(height: fitted(context, 16, 40)),
              BigButton(
                label: 'أنا ${_player.name}، جاهز!',
                color: AppColors.turquoise,
                textColor: AppColors.ink,
                onPressed: () => ref.read(gameProvider.notifier).beginTurn(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact standings so everyone sees the scores between turns. Players in
/// solo mode, the two teams in team mode. Scrolls sideways for big groups.
class ScoreStrip extends StatelessWidget {
  const ScoreStrip({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final current = game.currentPlayer;
    final currentTeam = game.teamOf(current);
    final items = game.isTeams
        ? [for (final s in game.standings) _Item(s.label, s.emoji, null, s.score, s.color, s.players.contains(current) && currentTeam != null)]
        : [for (final p in game.roster) _Item(p.name, p.emoji, p.avatar, game.scoreOf(p), p.color, p == current)];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final it = items[i];
          return Container(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 12, 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: it.active ? .16 : .07),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: it.active ? it.color : Colors.white12, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PlayerAvatar(emoji: it.emoji, avatar: it.avatar, color: it.color, size: 32),
                const SizedBox(width: 6),
                Text('${it.label}  ${it.score}', style: AppText.small.copyWith(color: AppColors.cream)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Item {
  const _Item(this.label, this.emoji, this.avatar, this.score, this.color, this.active);
  final String label;
  final String emoji;
  final String? avatar;
  final int score;
  final Color color;
  final bool active;
}
