import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/name_plate.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/round_progress.dart';
import '../../widgets/slab.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/registry.dart';
import '../rounds/round_widgets.dart';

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
                  children: [PersonNext(player: _player, team: team, title: 'سلّم الجوال لـ', size: PersonNext.atTurn)],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Salloum(mood: HostMood.pointing, size: 104),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SpeechBubble(text: _line, delay: 600.ms),
                  ),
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
/// solo mode, the two teams in team mode. A few have their names with them; of
/// more there are only the faces, and a big group scrolls sideways.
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
    if (items.length <= 3) {
      return SizedBox(
        height: 46,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            spacing: 10,
            children: [
              for (final it in items)
                NamePlate(
                  emoji: it.emoji,
                  avatar: it.avatar,
                  name: it.label,
                  color: it.color,
                  score: it.score,
                  high: 34,
                  look: it.active ? SlabLook.violet : SlabLook.night,
                  rim: it.active ? it.color : Colors.white30,
                  ring: it.active ? AppColors.gold : null,
                ),
            ],
          ),
        ),
      );
    }
    return SizedBox(
      height: 62,
      child: Center(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 9),
          itemBuilder: (_, i) => _FaceScore(items[i]),
        ),
      ),
    );
  }
}

/// A face with its points below it. The one whose turn it is stands out.
class _FaceScore extends StatelessWidget {
  const _FaceScore(this.it);
  final _Item it;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 50,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: EdgeInsets.only(top: it.active ? 1 : 5),
          child: PlayerAvatar(emoji: it.emoji, avatar: it.avatar, color: it.color, size: it.active ? 46 : 38, ring: it.active ? AppColors.gold : null),
        ),
        Positioned(
          bottom: 2,
          child: Slab(
            look: it.active ? SlabLook.gold : SlabLook.night,
            radius: 11,
            depth: 2,
            shadow: false,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Text('${it.score}', style: AppText.big.copyWith(fontSize: 14, height: 1.2, color: it.active ? AppColors.ink : AppColors.cream)),
          ),
        ),
      ],
    ),
  );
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
