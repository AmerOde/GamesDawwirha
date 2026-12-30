import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/host_lines.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/duel/duel_intro.dart';
import '../../features/rounds/duel/split_field.dart';
import '../../game/models.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/night_background.dart';
import '../../widgets/round_poster.dart';
import '../../widgets/round_progress.dart';
import '../../widgets/rule_row.dart';
import '../../widgets/show_time.dart';
import '../../widgets/slab.dart';
import '../rival.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_record.dart';
import '../solo_widgets.dart';

/// Before every round: what it is and how it goes. Before the first one the
/// two of them come on.
class SoloIntroView extends StatefulWidget {
  const SoloIntroView({super.key, required this.game});
  final SoloState game;

  @override
  State<SoloIntroView> createState() => _SoloIntroViewState();
}

class _SoloIntroViewState extends State<SoloIntroView> {
  late bool _opening = widget.game.index == 0;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 380),
    child: _opening
        ? SoloOpening(key: const ValueKey('opening'), game: widget.game, onReady: () => setState(() => _opening = false))
        : _RoundIntro(key: const ValueKey('round'), game: widget.game),
  );
}

/// The player against سلّوم: their halves of the screen meet in a lightning.
class SoloOpening extends ConsumerStatefulWidget {
  const SoloOpening({super.key, required this.game, required this.onReady});
  final SoloState game;
  final VoidCallback onReady;

  @override
  ConsumerState<SoloOpening> createState() => _SoloOpeningState();
}

class _SoloOpeningState extends ConsumerState<SoloOpening> with SingleTickerProviderStateMixin {
  late final RivalForm _form = widget.game.form;
  late final Player _him = _form.player;
  late final _line = HostLines.pick(SoloLines.opening(_form), widget.game.me.name);
  late final AnimationController _clock = AnimationController(
    vsync: this,
    upperBound: DuelIntro.all.toDouble(),
    duration: const Duration(milliseconds: DuelIntro.all),
  )..addListener(() => _cues.at(_clock.value));

  final _cues = Cues([
    (SplitField.starts.round(), () => Sfx.instance.play(Sound.whoosh)),
    (
      SplitField.meets.round(),
      () => Sfx.instance
        ..play(Sound.thunder)
        ..heavy(),
    ),
    (
      DuelIntro.stamped,
      () => Sfx.instance
        ..play(Sound.stamp)
        ..medium(),
    ),
  ]);
  bool _begun = false;

  static const _card = (
    title: 'التحدّي!',
    rules: [
      (Icons.people_alt_rounded, AppColors.turquoise, 'كل جولة أنت ضد سلّوم، والنقاط بينكم'),
      (Icons.casino_rounded, AppColors.gold, 'كل جولتين، عجلة الحظ تساعد اللي متأخر'),
      (Icons.local_fire_department_rounded, AppColors.coral, 'آخر جولة دبل… ومعها رهان'),
    ],
    counts: Icons.emoji_events_rounded,
    button: 'يلا!',
    sign: GameArt.duel,
    color: AppColors.gold,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      _clock.value = _clock.upperBound;
    } else {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context), edges = MediaQuery.viewPaddingOf(context);
    final pose = DuelIntro.board(size, edges, first: Side.me.color, second: Side.him.color);
    final won = ref.watch(soloRecordProvider).tally(_form), him = _him.copyWith(name: _form.full), pair = (widget.game.me, him);
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.stage,
        veil: SceneVeil.soft,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SplitField(
              pose: pose,
              opening: _clock,
              stands: DuelFighters(pair: pair, pose: pose, clock: _clock),
            ),
            DuelIntro(
              pair: pair,
              scores: (won.won, won.lost),
              pose: pose,
              clock: _clock,
              line: _line,
              onReady: widget.onReady,
              card: (
                title: _card.title,
                rules: _card.rules,
                counts: _card.counts,
                button: _card.button,
                sign: _card.sign,
                color: _card.color,
                mood: _form.mood,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIntro extends ConsumerStatefulWidget {
  const _RoundIntro({super.key, required this.game});
  final SoloState game;

  @override
  ConsumerState<_RoundIntro> createState() => _RoundIntroState();
}

class _RoundIntroState extends ConsumerState<_RoundIntro> {
  late final _line = HostLines.pick(widget.game.isLast ? SoloLines.lastRound : widget.game.round.intro, widget.game.me.name);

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
    final g = widget.game, round = g.round, boost = g.boost;
    final extras = [if (g.isLast) '🔥 الجولة الأخيرة: كل النقاط دبل', if (boost != null) '⚡ نقاط ${boost == Side.me ? g.me.name : 'سلّوم'} دبل بهالجولة'];
    return NightBackground(
      scene: round.scene,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              SizedBox(height: fitted(context, 10, 24)),
              RoundProgress(current: g.index, total: g.plan.length).animate().fadeIn().slideY(begin: -.5),
              Expanded(
                child: Middle(
                  children: [
                    RoundPoster(title: round.label, cover: round.cover, art: round.art, emoji: round.emoji, rays: g.isLast ? AppColors.orange : AppColors.gold),
                    for (final words in extras)
                      Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Slab(
                              look: SlabLook.of(AppColors.orange, text: Colors.white),
                              radius: 18,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: Text(words, style: AppText.button.copyWith(fontSize: 19, color: Colors.white)),
                            ),
                          )
                          .animate(delay: (RoundPoster.named + 120).ms)
                          .fadeIn(duration: 100.ms)
                          .scale(begin: const Offset(.4, .4), curve: Curves.elasticOut, duration: 900.ms),
                    const SizedBox(height: 14),
                    RuleList(
                      children: [
                        for (final (i, r) in round.rules(g).indexed)
                          RuleRow(r, number: i + 1).animate(delay: (RoundPoster.named + 120 * (i + 1)).ms).fadeIn().slideX(begin: .2),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Salloum(mood: g.isLast ? HostMood.announcing : g.form.mood, size: fitted(context, 84, 100)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SpeechBubble(text: _line, maxWidth: 400, delay: RoundPoster.named.ms),
                  ),
                ],
              ).animate(delay: RoundPoster.named.ms).fadeIn().slideY(begin: .3),
              SizedBox(height: fitted(context, 8, 14)),
              BigButton(label: 'يلا!', icon: Icons.play_arrow_rounded, shine: true, onPressed: () => ref.read(soloProvider.notifier).beginRound()),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}
