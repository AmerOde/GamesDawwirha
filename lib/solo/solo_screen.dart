import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/music.dart';
import '../core/nav.dart';
import '../core/sfx.dart';
import '../core/theme.dart';
import '../widgets/game_dialog.dart';
import '../widgets/keep_awake.dart';
import '../widgets/music_spot.dart';
import '../widgets/pause_scope.dart';
import '../widgets/slab.dart';
import '../widgets/wheel_wipe.dart';
import 'solo_game.dart';
import 'views/finger_view.dart';
import 'views/luck_view.dart';
import 'views/mind_view.dart';
import 'views/proverb_view.dart';
import 'views/quiz_view.dart';
import 'views/riddle_view.dart';
import 'views/solo_board.dart';
import 'views/solo_intro.dart';
import 'views/solo_winner.dart';
import 'views/stakes_view.dart';

/// Hosts an evening against سلّوم, as GameScreen does for a group: the view for
/// where it is, a question before leaving, the screen on, and clocks that
/// stand still while the game is not in front of the player.
class SoloScreen extends StatelessWidget {
  const SoloScreen({super.key});

  @override
  Widget build(BuildContext context) => const KeepAwake(child: PauseScope(child: _Solo()));
}

class _Solo extends ConsumerWidget {
  const _Solo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = ref.watch(soloProvider.select((g) => g == null ? null : (g.phase, g.index)));
    if (at == null) return const Scaffold(backgroundColor: AppColors.nightTop);
    final (phase, index) = at;
    final game = ref.read(soloProvider)!, key = ValueKey('$phase-$index');
    final Widget view = switch (phase) {
      SoloPhase.intro => SoloIntroView(key: key, game: game),
      SoloPhase.playing => switch (game.round) {
        SoloRound.quiz || SoloRound.dialect => QuizView(key: key),
        SoloRound.riddle => RiddleView(key: key),
        SoloRound.proverb => SoloProverbView(key: key),
        SoloRound.mind => MindView(key: key),
        SoloRound.finger => FingerView(key: key),
      },
      SoloPhase.board => SoloBoardView(key: key),
      SoloPhase.luck => LuckView(key: key),
      SoloPhase.stakes => StakesView(key: key),
      SoloPhase.finished => SoloWinnerView(key: key),
    };

    return PopScope(
      canPop: phase == SoloPhase.finished,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          ref.read(soloProvider.notifier).quit();
          return;
        }
        final leave = await PauseScope.maybeOf(context)!.during(() => _confirmExit(context));
        if (leave && context.mounted) {
          ref.read(soloProvider.notifier).quit();
          Navigator.of(context).pop();
        }
      },
      child: MusicSpot(
        switch (phase) {
          SoloPhase.intro || SoloPhase.board || SoloPhase.stakes => MusicLevel.low,
          _ => MusicLevel.none,
        },
        child: Scaffold(
          body: WheelWipe(
            part: switch (phase) {
              SoloPhase.luck || SoloPhase.stakes || SoloPhase.finished => phase,
              _ => index,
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
      builder: (context) => GameDialog(
        title: 'تطلع؟ ترا سلّوم بيقول إنك هربت 🏃',
        choices: [
          DialogChoice('لا، أكمّل', () => Navigator.pop(context, false)),
          DialogChoice('إيه، اطلع', () => Navigator.pop(context, true), look: SlabLook.wrong),
        ],
      ),
    );
    return yes ?? false;
  }
}
