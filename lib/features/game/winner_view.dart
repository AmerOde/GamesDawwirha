import 'dart:async';
import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ads.dart';
import '../../content/packs.dart';
import '../../content/question_bank.dart';
import '../../content/seen_store.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fit.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../result/result_screen.dart';

/// Drum roll, then the winner: crown drop, confetti, fanfare, standings.
class WinnerView extends ConsumerStatefulWidget {
  const WinnerView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<WinnerView> createState() => _WinnerViewState();
}

class _WinnerViewState extends ConsumerState<WinnerView> {
  final _confettiL = ConfettiController(duration: const Duration(seconds: 3));
  final _confettiR = ConfettiController(duration: const Duration(seconds: 3));
  final _confettiC = ConfettiController(duration: const Duration(milliseconds: 600));
  late final List<Standing> _ranking = widget.game.standings;
  late final List<Standing> _winners = _ranking.where((p) => p.score == _ranking.first.score).toList();
  late final String _winnerName = _winners.map((p) => p.label).join(' و');

  /// Everyone on zero: nobody gets the crown, سلّوم teases the whole majlis.
  late final bool _nobody = _ranking.first.score == 0;
  bool get _tie => _winners.length > 1;

  /// One player alone: no crown fight, just their result.
  late final bool _solo = widget.game.roster.length == 1;

  bool _revealed = false;
  Timer? _timer;
  late String _line = HostLines.pick(HostLines.drumroll);

  @override
  void initState() {
    super.initState();
    Sfx.instance.play(Sound.drumroll);
    Ads.instance.partyFinished();
    _timer = Timer(const Duration(milliseconds: 2300), _reveal);
  }

  void _reveal() {
    if (!mounted) return;
    setState(() {
      _revealed = true;
      _line = _solo
          ? _soloLine()
          : _nobody
          ? 'صفر للكل! الشاي الليلة عليكم كلكم ☕'
          : _tie
          ? 'تعادل! ما قدرت أفرّق بينكم 😅'
          : HostLines.pick(HostLines.winner, _winnerName);
    });
    if (_nobody) {
      Sfx.instance
        ..play(Sound.wrong)
        ..heavy();
      return;
    }
    Sfx.instance
      ..play(Sound.win)
      ..heavy();
    _confettiC.play();
    _confettiL.play();
    _confettiR.play();
  }

  /// سلّوم's verdict for a player alone, by how many they got right.
  String _soloLine() {
    final st = widget.game.stats[widget.game.roster.single.id]!;
    final rate = st.answered == 0 ? (st.proverbsWon > 0 ? 1.0 : 0.0) : st.correct / st.answered;
    if (_nobody) return 'ولا نقطة؟ عيدها… وأنا متأكد بتكسّرها 😅';
    if (rate >= .8) return 'وحش! ${widget.game.roster.single.name} ما يغلبه أحد 🔥';
    if (rate >= .5) return 'مو بطّال أبداً! جرّب مرة ثانية وكسّر رقمك 💪';
    return 'بداية… الجولة الجاية بتكون أحسن، أنا معك 😉';
  }

  @override
  void dispose() {
    _timer?.cancel();
    Sfx.instance.stop(Sound.drumroll);
    _confettiL.dispose();
    _confettiR.dispose();
    _confettiC.dispose();
    super.dispose();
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

  /// Three or more on the board and someone scored: show the podium.
  bool get _podium => _ranking.length >= 3 && !_nobody;

  /// A party popper beside the title; [flip] mirrors it for the other side.
  Widget _burst({bool flip = false}) => Transform.flip(
    flipX: flip,
    child: Image.asset(GameArt.confettiBurst, width: 46, height: 46),
  ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack);

  Future<void> _home() async {
    await Ads.instance.betweenGames();
    if (!mounted) return;
    ref.read(gameProvider.notifier).quit();
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final top = _winners.first;
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.majlis,
        glow: _revealed && !_nobody ? AppColors.gold : null,
        child: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AnimatedOpacity(
                        opacity: _revealed ? 1 : 0,
                        duration: const Duration(milliseconds: 400),
                        child: GameIconButton(icon: Icons.home_rounded, tooltip: 'الرئيسية', onPressed: _revealed ? _home : null),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_revealed && !_nobody) _burst(flip: true),
                        Flexible(
                          child: Text(
                            !_revealed
                                ? (_solo ? 'ونتيجتك…' : 'والفايز هو…')
                                : _solo
                                ? 'نتيجتك'
                                : _nobody
                                ? 'ما أحد فاز!'
                                : _tie
                                ? 'تعادل!'
                                : 'فايز السهرة',
                            style: AppText.title,
                          ).animate(key: ValueKey(_revealed)).fadeIn().scale(begin: const Offset(.8, .8)),
                        ),
                        if (_revealed && !_nobody) _burst(),
                      ],
                    ),
                    SizedBox(
                      // Small phones scale the badge down so the podium shows.
                      height: fitted(context, 165, 250),
                      child: _revealed
                          ? FittedBox(
                              child: _WinnerBadge(
                                group: _nobody && !_solo ? const [] : _winners,
                                emoji: _nobody && !_solo ? '☕' : _winners.map((p) => p.emoji).join(),
                                avatar: (_nobody && !_solo) || _winners.length > 1 ? null : _winners.single.avatar,
                                color: _nobody ? AppColors.duneFar : top.color,
                                name: _nobody && !_solo ? 'صفر للكل' : _winnerName,
                                crown: !_nobody,
                              ),
                            )
                          : const _Suspense(),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: !_revealed
                          ? const SizedBox()
                          : ListView(
                              padding: EdgeInsets.zero,
                              children: [
                                if (_solo)
                                  _SoloStats(
                                    score: top.score,
                                    stats: widget.game.stats[widget.game.roster.single.id]!,
                                  ).animate(delay: 500.ms).fadeIn().slideY(begin: .3, curve: Curves.easeOutBack)
                                else ...[
                                  if (_podium) ...[
                                    _Podium(ranking: _ranking).animate(delay: 500.ms).fadeIn().slideY(begin: .3, curve: Curves.easeOutBack),
                                    const SizedBox(height: 12),
                                  ],
                                  for (final (i, p) in _ranking.indexed.skip(_podium ? 3 : 0))
                                    _RankRow(
                                      // Equal scores share a rank.
                                      rank: 1 + _ranking.where((o) => o.score > p.score).length,
                                      row: p,
                                      isWinner: !_nobody && p.score == top.score,
                                    ).animate(delay: (600 + 150 * i).ms).fadeIn().slideX(begin: -.3, curve: Curves.easeOutBack),
                                ],
                              ],
                            ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Salloum(
                          mood: !_revealed
                              ? HostMood.thinking
                              : _nobody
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
                    ),
                    const SizedBox(height: 12),
                    AnimatedOpacity(
                      opacity: _revealed ? 1 : 0,
                      duration: const Duration(milliseconds: 400),
                      child: Row(
                        children: [
                          Expanded(
                            child: BigButton(label: 'سهرة ثانية', shine: true, color: AppColors.orange, height: 60, onPressed: _revealed ? _rematch : null),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: BigButton(
                              label: 'شارك',
                              icon: Icons.ios_share_rounded,
                              color: AppColors.turquoise,
                              textColor: AppColors.ink,
                              height: 60,
                              onPressed: _revealed ? () => pushScreen(context, ResultScreen(game: widget.game)) : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
            // Confetti: two cannons from the top corners and a burst behind the winner.
            Align(alignment: Alignment.topLeft, child: _cannon(_confettiL, pi / 3)),
            Align(alignment: Alignment.topRight, child: _cannon(_confettiR, 2 * pi / 3)),
            Align(
              alignment: const Alignment(0, -.35),
              child: ConfettiWidget(
                confettiController: _confettiC,
                blastDirectionality: BlastDirectionality.explosive,
                numberOfParticles: 40,
                maxBlastForce: 45,
                minBlastForce: 15,
                gravity: .2,
                colors: _colors,
                createParticlePath: _star,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _colors = [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream];

  Widget _cannon(ConfettiController c, double dir) => ConfettiWidget(
    confettiController: c,
    blastDirection: dir,
    emissionFrequency: .08,
    numberOfParticles: 14,
    maxBlastForce: 30,
    minBlastForce: 12,
    gravity: .25,
    colors: _colors,
  );

  static Path _star(Size size) {
    final p = Path();
    final r = size.width / 2;
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5 - pi / 2;
      final rr = i.isEven ? r : r * .45;
      final pt = Offset(r + cos(a) * rr, r + sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }
}

/// A player alone: their points and how many they got right.
class _SoloStats extends StatelessWidget {
  const _SoloStats({required this.score, required this.stats});
  final int score;
  final PlayerStats stats;

  @override
  Widget build(BuildContext context) {
    Widget tile(String value, String label, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .7), width: 2),
        ),
        child: Column(
          children: [
            Text(
              value,
              textDirection: TextDirection.ltr,
              style: AppText.logo.copyWith(fontSize: 34, color: color),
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

/// Before the reveal: a pulsing mystery circle.
class _Suspense extends StatelessWidget {
  const _Suspense();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 170,
        height: 170,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: .08),
          border: Border.all(color: AppColors.gold, width: 5),
        ),
        alignment: Alignment.center,
        child: const Text(
          '؟',
          style: TextStyle(fontFamily: AppFonts.display, fontSize: 110, height: 1.4, color: AppColors.gold),
        ),
      ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: .92, end: 1.06, duration: 260.ms).shake(hz: 4, rotation: .03),
    );
  }
}

class _WinnerBadge extends StatelessWidget {
  const _WinnerBadge({required this.emoji, required this.color, required this.name, required this.crown, this.avatar, this.group = const []});
  final String emoji;

  /// Everyone sharing first place; on a tie their portraits share the circle.
  final List<Standing> group;
  final String? avatar;
  final Color color;
  final String name;
  final bool crown;

  @override
  Widget build(BuildContext context) {
    final tie = avatar == null && group.length > 1 && group.any((s) => s.avatar != null);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 200,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color.lerp(color, Colors.white, .35)!, color]),
                  border: Border.all(color: crown ? AppColors.gold : AppColors.sand, width: 6),
                  boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: .7), blurRadius: 50)],
                ),
                alignment: Alignment.center,
                child: tie
                    ? Padding(
                        padding: const EdgeInsets.all(14),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          runAlignment: WrapAlignment.center,
                          spacing: 2,
                          runSpacing: 2,
                          children: [
                            for (final s in group.take(4)) PlayerAvatar(emoji: s.emoji, avatar: s.avatar, color: s.color, size: group.length > 2 ? 58 : 66),
                          ],
                        ),
                      )
                    : avatar != null
                    ? ClipOval(
                        child: SizedBox.square(
                          dimension: 160,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
                            child: Image.asset(avatar!, width: 160, height: 160, fit: BoxFit.contain, alignment: Alignment.bottomCenter),
                          ),
                        ),
                      )
                    : FittedBox(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(emoji, style: const TextStyle(fontSize: 84)),
                        ),
                      ),
              ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms),
              // The crown drops in and lands with a bounce.
              if (crown)
                Positioned(
                  top: -6,
                  child: const GameIcon(emoji: '👑', asset: GameArt.crown, size: 70)
                      .animate(delay: 350.ms)
                      .moveY(begin: -260, end: 0, curve: Curves.bounceOut, duration: 800.ms)
                      .fadeIn(duration: 100.ms)
                      .then()
                      .rotate(begin: 0, end: .03, duration: 200.ms)
                      .then()
                      .shimmer(duration: 1200.ms, color: Colors.white),
                ),
            ],
          ),
        ),
        LanternFrame(
          width: 340,
          // The names of a tie go under each other.
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: group.length > 1 ? 420 : double.infinity),
            child: Text(
              name,
              style: AppText.logo.copyWith(fontSize: 58, color: AppColors.gold, height: 1.2),
              textAlign: TextAlign.center,
            ),
          ),
        ).animate(delay: 250.ms).fadeIn().scale(begin: const Offset(.5, .5), curve: Curves.easeOutBack),
      ],
    );
  }
}

/// 1-2-3 on pedestals, the winner in the middle, painted left to right.
class _Podium extends StatelessWidget {
  const _Podium({required this.ranking});
  final List<Standing> ranking;

  @override
  Widget build(BuildContext context) {
    final k = fitted(context, .7, 1);
    int rankOf(Standing s) => 1 + ranking.where((o) => o.score > s.score).length;
    Widget step(Standing s, double height, Color color) {
      final rank = rankOf(s);
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            PlayerAvatar(emoji: s.emoji, avatar: s.avatar, color: s.color, size: (rank == 1 ? 72 : 58) * k, ring: rank == 1 ? AppColors.gold : null),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(s.label, style: AppText.small.copyWith(color: AppColors.cream)),
            ),
            const SizedBox(height: 4),
            Container(
              height: height * k,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, .25)!, color]),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                border: Border.all(color: AppColors.cream.withValues(alpha: .5), width: 1.5),
              ),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GameIcon(emoji: '🏅', asset: GameArt.medal(rank), size: rank == 1 ? 30 : 24),
                    Text('${s.score}', style: AppText.big.copyWith(fontSize: 20, color: AppColors.ink)),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [step(ranking[1], 70, const Color(0xFFB9B4D6)), step(ranking[0], 96, AppColors.gold), step(ranking[2], 56, AppColors.orange)],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.rank, required this.row, required this.isWinner});
  final int rank;
  final Standing row;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: isWinner ? .16 : .07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isWinner ? AppColors.gold : Colors.white12, width: 2),
      ),
      child: Row(
        children: [
          GameArt.medal(rank) == null
              ? SizedBox(
                  width: 32,
                  child: Text('$rank', textAlign: TextAlign.center, style: AppText.big.copyWith(fontSize: 24)),
                )
              : GameIcon(emoji: '🏅', asset: GameArt.medal(rank), size: 27),
          const SizedBox(width: 10),
          PlayerAvatar(emoji: row.emoji, avatar: row.avatar, color: row.color, size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(row.label, style: AppText.body.copyWith(fontSize: 21)),
            ),
          ),
          const SizedBox(width: 8),
          Text('${row.score}', style: AppText.big.copyWith(color: isWinner ? AppColors.gold : AppColors.cream, fontSize: 26)),
        ],
      ),
    );
  }
}
