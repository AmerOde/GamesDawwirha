import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ads.dart';
import '../../content/packs.dart';
import '../../content/question_bank.dart';
import '../../content/seen_store.dart';
import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/score_bar.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../result/result_screen.dart';
import 'winner_show.dart';

/// Who won the سهرة, on the stage: the podium fills up from the third place
/// on, the drum rolls, and the winner comes up in the flash of all the lights.
class WinnerView extends ConsumerStatefulWidget {
  const WinnerView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<WinnerView> createState() => _WinnerViewState();
}

class _WinnerViewState extends ConsumerState<WinnerView> with SingleTickerProviderStateMixin, WinnerShow {
  @override
  late final List<Standing> ranking = widget.game.standings;

  late String _line = HostLines.pick(HostLines.drumroll);

  @override
  void initState() {
    super.initState();
    Ads.instance.partyFinished();
  }

  @override
  void onReveal() => _line = nobody
      ? 'صفر للكل! الشاي الليلة عليكم كلكم ☕'
      : tie
      ? 'تعادل! ما قدرت أفرّق بينكم 😅'
      : HostLines.pick(HostLines.winner, winnerName);

  /// Same players, same settings, fresh rounds.
  Future<void> _rematch() async {
    // Between سهرات: the only place a party ever shows an ad.
    await Ads.instance.betweenGames();
    if (!mounted) return;
    final g = widget.game;
    final packs = await ref.read(packsProvider.future);
    final theme = packToPlay(packs, g.settings.pack), settings = g.settings.copyWith(pack: theme.id);
    final bank = await ref.read(questionBankProvider.future);
    final seen = await ref.read(seenStoreProvider.future);
    ref.read(gameProvider.notifier).start(roster: g.roster, settings: settings, teams: g.teams, bank: bank, theme: theme, seen: seen);
  }

  Future<void> _home() async {
    await Ads.instance.betweenGames();
    if (!mounted) return;
    ref.read(gameProvider.notifier).quit();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return MusicSpot(
      MusicLevel.low,
      // The drum, the win and the cheering first.
      after: Duration(milliseconds: plan.all + 2000),
      child: Material(
        type: MaterialType.transparency,
        child: NightBackground(
          scene: GameScene.stage,
          veil: SceneVeil.soft,
          glow: revealed && !nobody ? AppColors.gold : null,
          child: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    _header(),
                    Expanded(child: _stage()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(children: [_host(), const SizedBox(height: 12), _buttons(), const SizedBox(height: 18)]),
                    ),
                  ],
                ),
              ),
              ...overAll,
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: SizedBox(
      height: 60,
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: AnimatedOpacity(
              opacity: revealed ? 1 : 0,
              duration: const Duration(milliseconds: 400),
              child: GameIconButton(icon: Icons.home_rounded, tooltip: 'الرئيسية', onPressed: revealed ? _home : null),
            ),
          ),
          Expanded(child: showTitle),
          const SizedBox(width: 52),
        ],
      ),
    ),
  );

  /// The podium or the winner, and the rest of the table under it.
  Widget _stage() => stage(
    under: [
      for (final (i, p) in ranking.indexed.skip(podium ? 3 : 0))
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ScoreBar.done(p, rank: rankOf(p), best: ranking.first.score),
        ).animate(delay: (1100 + 130 * i).ms).fadeIn().slideX(begin: -.3, curve: Curves.easeOutBack),
    ],
  );

  Widget _host() => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Salloum(
        mood: !revealed
            ? HostMood.thinking
            : nobody
            ? HostMood.sad
            : HostMood.celebrating,
        size: fitted(context, 76, 104),
      ),
      const SizedBox(width: 6),
      Expanded(child: Talk(_line)),
    ],
  );

  Widget _buttons() => AnimatedOpacity(
    opacity: revealed ? 1 : 0,
    duration: const Duration(milliseconds: 400),
    child: Row(
      children: [
        Expanded(
          child: BigButton(label: 'سهرة ثانية', shine: true, color: AppColors.orange, height: 60, onPressed: revealed ? _rematch : null),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BigButton(
            label: 'شارك',
            icon: Icons.ios_share_rounded,
            color: AppColors.turquoise,
            textColor: AppColors.ink,
            height: 60,
            onPressed: revealed ? () => pushScreen(context, ResultScreen(game: widget.game)) : null,
          ),
        ),
      ],
    ),
  );
}
