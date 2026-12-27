import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/keep_awake.dart';
import '../../widgets/pause_scope.dart';
import '../host/host_lines.dart';
import 'bet_view.dart';
import '../rounds/act_turn_view.dart';
import '../rounds/duel_view.dart';
import '../rounds/fingers_round_view.dart';
import '../rounds/proverb_round_view.dart';
import '../rounds/trivia_turn_view.dart';
import '../rounds/wheel_view.dart';
import '../rounds/who_round_view.dart';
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
      GamePhase.turn => switch (game.round) {
        RoundType.trivia || RoundType.dialect => TriviaTurnView(key: key, game: game),
        RoundType.actIt => ActTurnView(key: key, game: game),
        _ => throw StateError('${game.round} has no per-player turns'),
      },
      GamePhase.playing => switch (game.round) {
        RoundType.whoAmongUs => WhoRoundView(key: key, game: game),
        RoundType.proverb => ProverbRoundView(key: key, game: game),
        RoundType.fingers => FingersRoundView(key: key, game: game),
        _ => throw StateError('${game.round} is not a group round'),
      },
      GamePhase.roundScores => ScoreboardView(key: key, game: game),
      GamePhase.wheel => WheelView(key: key, game: game),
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
      child: Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: zoomFadeTransition,
          child: view,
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
