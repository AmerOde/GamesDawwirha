import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/keep_awake.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/pause_scope.dart';
import '../../widgets/wheel_wipe.dart';
import '../host/host_lines.dart';
import '../rounds/duel/duel_view.dart';
import '../rounds/registry.dart';
import 'bet_view.dart';
import 'pass_phone_view.dart';
import 'round_intro_view.dart';
import 'scoreboard_view.dart';
import 'winner_view.dart';

/// Hosts a whole سهرة: shows the view for the current [GamePhase] and asks
/// before leaving mid-game. The screen stays on, and the clocks stop whenever
/// the game is not in front of everyone.
class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) => const KeepAwake(child: PauseScope(child: _Game()));
}

class _Game extends ConsumerWidget {
  const _Game();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(gameProvider);
    if (game == null) return const Scaffold(backgroundColor: AppColors.nightTop);

    // A new key per step makes AnimatedSwitcher play the transition.
    final key = ValueKey('${game.phase}-${game.roundIndex}-${game.turnIndex}');
    final Widget view = switch (game.phase) {
      GamePhase.roundIntro => RoundIntroView(key: key, game: game),
      GamePhase.passPhone => PassPhoneView(key: key, game: game),
      GamePhase.turn || GamePhase.playing => game.round.spec.view(game, key: key),
      GamePhase.roundScores => ScoreboardView(key: key, game: game),
      GamePhase.wheel => RoundType.wheel.spec.view(game, key: key),
      GamePhase.duel => DuelView(key: key, game: game),
      GamePhase.bet => BetView(key: key, game: game),
      GamePhase.betReveal => BetRevealView(key: key, game: game),
      GamePhase.finished => WinnerView(key: key, game: game),
    };

    return PopScope(
      canPop: game.phase == GamePhase.finished,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          ref.read(gameProvider.notifier).quit();
          return;
        }
        final leave = await PauseScope.maybeOf(context)!.during(() => _confirmExit(context));
        if (leave && context.mounted) {
          ref.read(gameProvider.notifier).quit();
          Navigator.of(context).pop();
        }
      },
      child: MusicSpot(
        // Where the phone goes round and people talk. The rest is for thinking,
        // or has sounds of its own.
        switch (game.phase) {
          GamePhase.roundIntro || GamePhase.passPhone || GamePhase.roundScores || GamePhase.bet => MusicLevel.low,
          _ => MusicLevel.none,
        },
        child: Scaffold(
          body: WheelWipe(
            part: switch (game.phase) {
              GamePhase.wheel || GamePhase.duel || GamePhase.bet || GamePhase.betReveal || GamePhase.finished => game.phase,
              _ => game.roundIndex,
            },
            softly: (view) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: zoomFadeTransition,
              child: view,
            ),
            child: view,
          ),
        ),
      ),
    );
  }

  static Future<bool> _confirmExit(BuildContext context) async {
    Sfx.instance.play(Sound.pop);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.nightMid,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: const Text(HostLines.exitConfirm, style: AppText.big, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('لا، نكمّل', style: AppText.button.copyWith(color: AppColors.turquoise)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('إيه، اطلع', style: AppText.button.copyWith(color: AppColors.coral)),
          ),
        ],
      ),
    );
    return yes ?? false;
  }
}
