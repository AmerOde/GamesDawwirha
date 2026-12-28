import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ads/ads.dart';
import '../../content/packs.dart';
import '../../content/question_bank.dart';
import '../../content/seen_store.dart';
import '../../core/music.dart';
import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/music_spot.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/show_time.dart';
import '../../widgets/show_title.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../result/result_screen.dart';
import 'winner_stage.dart';

/// Who won the سهرة, on the stage: the podium fills up from the third place
/// on, the drum rolls, and the winner comes up in the flash of all the lights.
class WinnerView extends ConsumerStatefulWidget {
  const WinnerView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<WinnerView> createState() => _WinnerViewState();
}

class _WinnerViewState extends ConsumerState<WinnerView> with SingleTickerProviderStateMixin {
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

  /// Three or more on the board and someone scored: show the podium.
  late final bool _podium = _ranking.length >= 3 && !_nobody;

  /// Equal scores share a rank.
  int _rankOf(Standing s) => 1 + _ranking.where((o) => o.score > s.score).length;
  late final List<int> _ranks = _podium ? [for (final s in _ranking.take(3)) _rankOf(s)] : const [];
  late final _plan = WinnerPlan(_ranks);

  /// The show, in milliseconds.
  late final AnimationController _c = AnimationController(
    vsync: this,
    upperBound: _plan.all.toDouble(),
    duration: Duration(milliseconds: _plan.all),
  )..addListener(_tick);

  late final _cues = Cues([
    (150, () => Sfx.instance.play(Sound.spot)),
    for (final rank in _plan.lower)
      (
        _plan.up(rank),
        () => Sfx.instance
          ..play(Sound.slam)
          ..medium(),
      ),
    (_plan.roll, () => Sfx.instance.play(Sound.drumroll)),
    (_plan.reveal, _reveal),
    if (!_nobody)
      (
        _plan.crowned,
        () => Sfx.instance
          ..play(Sound.star3)
          ..medium(),
      ),
  ]);

  bool _begun = false, _revealed = false;
  late String _title = _titleAt(0);
  late String _line = HostLines.pick(HostLines.drumroll);

  @override
  void initState() {
    super.initState();
    Ads.instance.partyFinished();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    NightBackground.prepare(context, GameScene.stage);
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      _c.value = _c.upperBound;
      _reveal();
    } else {
      _c.forward();
    }
  }

  void _tick() {
    _cues.at(_c.value);
    final title = _titleAt(_c.value);
    if (title != _title) setState(() => _title = title);
  }

  /// What the show has come to.
  String _titleAt(double t) {
    if (t >= _plan.reveal) {
      return _solo
          ? 'نتيجتك'
          : _nobody
          ? 'ما أحد فاز!'
          : _tie
          ? 'تعادل!'
          : 'فايز السهرة';
    }
    if (t < _plan.roll - 150) {
      for (final rank in _plan.lower) {
        if (t < _plan.up(rank) + 550) return rank == 3 ? 'المركز الثالث' : 'المركز الثاني';
      }
    }
    return _solo ? 'ونتيجتك...' : 'والفايز هو...';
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
    if (MediaQuery.disableAnimationsOf(context)) return;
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
    _c.dispose();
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

  /// A party popper beside the title; [flip] mirrors it for the other side.
  Widget _burst({bool flip = false}) => Transform.flip(
    flipX: flip,
    child: Image.asset(GameArt.confettiBurst, width: 40, height: 40),
  ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(.3, .3), curve: Curves.easeOutBack);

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
      after: Duration(milliseconds: _plan.all + 2000),
      child: Material(
        type: MaterialType.transparency,
        child: NightBackground(
          scene: GameScene.stage,
          veil: SceneVeil.soft,
          glow: _revealed && !_nobody ? AppColors.gold : null,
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
              _Flash(clock: _c, at: _plan.reveal),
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
              opacity: _revealed ? 1 : 0,
              duration: const Duration(milliseconds: 400),
              child: GameIconButton(icon: Icons.home_rounded, tooltip: 'الرئيسية', onPressed: _revealed ? _home : null),
            ),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_revealed && !_nobody) _burst(flip: true),
                  ShowTitle(
                    _title,
                    size: 42,
                  ).animate(key: ValueKey(_title)).fadeIn(duration: 160.ms).scale(begin: const Offset(1.5, 1.5), curve: Curves.easeOutBack, duration: 320.ms),
                  if (_revealed && !_nobody) _burst(),
                ],
              ),
            ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    ),
  );

  /// The podium or the winner, and the rest of the table under it.
  Widget _stage() => LayoutBuilder(
    builder: (context, room) {
      final size = MediaQuery.sizeOf(context), high = (size.height * .43).clamp(270.0, 470.0), wide = room.maxWidth - 32;
      (String, String?) face(Player p) => (p.emoji, p.avatar);
      // A team wins with all of its players.
      List<(String, String?)> side(Standing s) => [for (final p in s.players) face(p)];
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: WinnerLights(
              clock: _c,
              plan: _plan,
              faces: _podium
                  ? WinnerPodium.faces(wide, high, _ranks)
                  : {
                      1: [Offset(wide / 2, size.height * .19)],
                    },
            ),
          ),
          ClipRect(
            clipper: _ShowEdges(_c),
            child: ListView(
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              children: [
                if (_podium)
                  WinnerPodium(top: _ranking.take(3).toList(), ranks: _ranks, plan: _plan, clock: _c, high: high)
                else
                  WinnerStand(
                    name: _nobody && !_solo ? 'صفر للكل' : _winnerName,
                    people: _nobody && !_solo ? const [] : [for (final s in _winners) ...side(s)],
                    rivals: _ranking.length > 2 ? const [] : [for (final s in _ranking) side(s)],
                    plan: _plan,
                    clock: _c,
                    size: size,
                  ),
                const SizedBox(height: 14),
                if (_revealed)
                  if (_solo)
                    _SoloStats(
                      score: _ranking.first.score,
                      stats: widget.game.stats[widget.game.roster.single.id]!,
                    ).animate(delay: 1200.ms).fadeIn().slideY(begin: .3, curve: Curves.easeOutBack)
                  else
                    for (final (i, p) in _ranking.indexed.skip(_podium ? 3 : 0))
                      _RankRow(
                        rank: _rankOf(p),
                        row: p,
                        isWinner: !_nobody && p.score == _ranking.first.score,
                      ).animate(delay: (1100 + 130 * i).ms).fadeIn().slideX(begin: -.3, curve: Curves.easeOutBack),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _host() => Row(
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
  );

  Widget _buttons() => AnimatedOpacity(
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
  );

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

/// The list under the podium ends at سلّوم. What falls and flies in the show
/// comes from over its upper edge, so that one is open until the show is over.
class _ShowEdges extends CustomClipper<Rect> {
  _ShowEdges(this.clock) : super(reclip: clock);
  final Animation<double> clock;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-99, clock.isCompleted ? 0 : -999, size.width + 99, size.height);

  @override
  bool shouldReclip(_ShowEdges old) => old.clock != clock;
}

/// All the lights at once, when the winner is there.
class _Flash extends StatelessWidget {
  const _Flash({required this.clock, required this.at});
  final Animation<double> clock;
  final int at;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: clock,
      builder: (_, _) {
        final t = clock.value, light = t < at - 40 ? 0.0 : .85 * (1 - span(t, at, at + 340, Curves.easeOut));
        return light <= 0
            ? const SizedBox.expand()
            : ColoredBox(
                color: Colors.white.withValues(alpha: light),
                child: const SizedBox.expand(),
              );
      },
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
