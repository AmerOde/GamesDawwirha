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
import '../../game/models.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/score_bar.dart';
import '../../widgets/slab.dart';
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

  @override
  late final bool solo = widget.game.roster.length == 1;

  late String _line = HostLines.pick(HostLines.drumroll);

  @override
  void initState() {
    super.initState();
    Ads.instance.partyFinished();
  }

  @override
  void onReveal() => _line = solo
      ? _soloLine()
      : nobody
      ? 'صفر للكل! الشاي الليلة عليكم كلكم ☕'
      : tie
      ? 'تعادل! ما قدرت أفرّق بينكم 😅'
      : HostLines.pick(HostLines.winner, winnerName);

  /// سلّوم's verdict for a player alone, by how many they got right.
  String _soloLine() {
    final st = widget.game.stats[widget.game.roster.single.id]!;
    final rate = st.answered == 0 ? (st.proverbsWon > 0 ? 1.0 : 0.0) : st.correct / st.answered;
    if (nobody) return 'ولا نقطة؟ عيدها… وأنا متأكد بتكسّرها 😅';
    if (rate >= .8) return 'وحش! ${widget.game.roster.single.name} ما يغلبه أحد 🔥';
    if (rate >= .5) return 'مو بطّال أبداً! جرّب مرة ثانية وكسّر رقمك 💪';
    return 'بداية… الجولة الجاية بتكون أحسن، أنا معك 😉';
  }

  /// Same players, same settings, fresh rounds.
  Future<void> _rematch() async {
    // Between سهرات: the only place a party ever shows an ad.
    await Ads.instance.betweenGames();
    if (!mounted) return;
    final g = widget.game;
    final packs = await ref.read(packsProvider.future);
    final settings = g.settings.copyWith(pack: packToPlay(packs, g.settings.pack).id);
    final bank = await ref.read(questionBankProvider.future);
    final seen = await ref.read(seenStoreProvider.future);
    ref.read(gameProvider.notifier).start(roster: g.roster, settings: settings, teams: g.teams, bank: bank, seen: seen);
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
    under: solo
        ? [
            _SoloStats(
              score: ranking.first.score,
              stats: widget.game.stats[widget.game.roster.single.id]!,
            ).animate(delay: 1200.ms).fadeIn().slideY(begin: .3, curve: Curves.easeOutBack),
          ]
        : [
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
      Expanded(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: SpeechBubble(key: ValueKey(_line), text: _line, maxWidth: 400),
        ),
      ),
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

/// A player alone: their points and how many they got right.
class _SoloStats extends StatelessWidget {
  const _SoloStats({required this.score, required this.stats});
  final int score;
  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    Widget tile(String value, String label, Color color) => Expanded(
      child: Slab(
        look: SlabLook.night,
        rim: color,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              textDirection: TextDirection.ltr,
              style: AppText.logo.copyWith(fontSize: 34, height: 1.3, color: color),
            ),
            Text(label, style: AppText.small.copyWith(color: AppColors.sand)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        tile('$score', 'نقطة', AppColors.gold),
        if (stats.answered > 0) ...[const SizedBox(width: 10), tile('${stats.correct}/${stats.answered}', 'جواب صح', AppColors.turquoise)],
        if (stats.proverbsWon > 0) ...[const SizedBox(width: 10), tile('${stats.proverbsWon}', 'مثل عرفته', AppColors.orange)],
      ],
    );
  }
}
