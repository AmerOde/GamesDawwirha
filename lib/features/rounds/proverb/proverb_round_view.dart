import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/category_look.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/sadu.dart';
import '../../../widgets/show_card.dart';
import '../../../widgets/show_title.dart';
import '../../../widgets/slab.dart';
import '../../../widgets/step_coins.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'proverb_lines.dart';
import 'proverb_round.dart';

enum _Stage { ask, revealed, judged }

/// كمّل المثل: سلّوم reads the start of a proverb, the fastest in the
/// majlis shouts the end, and whoever holds the phone picks who got it.
class ProverbRoundView extends ConsumerStatefulWidget {
  const ProverbRoundView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<ProverbRoundView> createState() => _ProverbRoundViewState();
}

class _ProverbRoundViewState extends ConsumerState<ProverbRoundView> {
  late final List<ProverbItem> _items = ref.read(gameProvider.notifier).drawProverbs();
  int _i = 0;
  _Stage _stage = _Stage.ask;
  Player? _winner;
  bool _showMeaning = false;
  late String _line = _askLine();

  String _askLine() => widget.game.roster.length == 1 ? HostLines.pick(ProverbLines.askAlone) : HostLines.pick(ProverbLines.ask);
  HostMood _mood = HostMood.thinking;

  ProverbItem get _p => _items[_i];
  bool get _last => _i == _items.length - 1;

  void _reveal() {
    Sfx.instance
      ..play(Sound.flip)
      ..light();
    setState(() {
      _stage = _Stage.revealed;
      _line = widget.game.roster.length == 1 ? 'عرفته؟ اكبس على صورتك 👇' : 'مين قالها أول؟ اكبس على اسمه 👇';
      _mood = HostMood.happy;
    });
  }

  void _judge(Player? winner) {
    if (_stage != _Stage.revealed) return;
    ref.read(gameProvider.notifier).recordProverb(winner);
    setState(() {
      _stage = _Stage.judged;
      _winner = winner;
      if (winner != null) {
        _line = HostLines.pick(ProverbLines.win, winner.name);
        _mood = HostMood.celebrating;
      } else {
        _line = HostLines.pick(ProverbLines.none);
        _mood = HostMood.sad;
      }
    });
    if (winner != null) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
    } else {
      Sfx.instance.play(Sound.wrong);
    }
  }

  void _next() {
    if (_last) {
      ref.read(gameProvider.notifier).finishRound();
      return;
    }
    setState(() {
      _i++;
      _stage = _Stage.ask;
      _winner = null;
      _showMeaning = false;
      _line = _askLine();
      _mood = HostMood.thinking;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(gameProvider) ?? widget.game;
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: const ProverbRound().scene,
        veil: SceneVeil.strong,
        glow: _winner?.color,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    RoundChip(g.round, art: const ProverbRound().art),
                    const Spacer(),
                    StepCoins(count: _items.length, index: _i),
                  ],
                ),
                SizedBox(height: fitted(context, 10, 18)),
                Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: _ProverbCard(
                        key: ValueKey(_i),
                        item: _p,
                        revealed: _stage != _Stage.ask,
                        showMeaning: _showMeaning,
                        // More than four faces take two rows under it.
                        low: widget.game.roster.length > 4 && !_showMeaning,
                      ),
                    ),
                    if (_stage == _Stage.judged && !_showMeaning) _explain().animate(delay: 500.ms).fadeIn(duration: 200.ms).scale(curve: Curves.easeOutBack),
                  ],
                ),
                Expanded(child: _actions(g)),
                HostRow(mood: _mood, line: _line, size: fitted(context, 84, 100)),
                const SizedBox(height: 10),
                SizedBox(height: 66, child: _bottomButton(g)),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Hangs on the lower edge of the card, where the meaning will be.
  Widget _explain() => PressSlab(
    key: const ValueKey('meaning'),
    onTap: () => setState(() => _showMeaning = true),
    radius: 18,
    depth: 5,
    padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 16, 3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        const GameIcon(emoji: '💡', asset: GameArt.bulb, size: 25),
        Text('اشرح المثل', style: AppText.button.copyWith(color: AppColors.cream, fontSize: 19)),
      ],
    ),
  );

  Widget _actions(GameState g) {
    switch (_stage) {
      case _Stage.ask:
        return Center(
          child: ScreenTitle(
            widget.game.roster.length == 1 ? 'كمّله بصوت عالي!' : 'أسرع واحد يكمّل!',
            art: GameArt.chat,
            size: 32,
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.06, duration: 600.ms),
        );
      case _Stage.revealed:
        return PlayerGrid(
          players: g.roster,
          itemBuilder: (p, avatar) => PlayerPick(player: p, size: avatar, onTap: () => _judge(p)),
        );
      case _Stage.judged:
        return Middle(
          children: [
            if (_winner case final winner?)
              WhoGotIt(winner, points: PartyNumbers.proverbPoints * widget.game.multiplier)
            else
              const Salloum(mood: HostMood.facepalm, size: 130).animate().shake(),
          ],
        );
    }
  }

  Widget _bottomButton(GameState g) => switch (_stage) {
    _Stage.ask => BigButton(label: 'اكشف الجواب', icon: Icons.visibility_rounded, height: 60, onPressed: _reveal),
    _Stage.revealed => Center(
      child: TextButton(
        onPressed: () => _judge(null),
        child: Text(g.roster.length == 1 ? 'ما عرفته 🤷' : 'ولا أحد عرفه 🤷', style: AppText.button.copyWith(color: AppColors.sand, fontSize: 20)),
      ),
    ),
    _Stage.judged => BigButton(
      label: _last ? roundEndLabel(g) : 'المثل الجاي',
      icon: _last ? null : Icons.arrow_forward_rounded,
      color: _last ? AppColors.gold : AppColors.orange,
      textColor: _last ? AppColors.ink : Colors.white,
      height: 60,
      onPressed: _next,
    ).animate().fadeIn(duration: 200.ms).slideY(begin: .6, curve: Curves.easeOutBack),
  };
}

class _ProverbCard extends StatelessWidget {
  const _ProverbCard({super.key, required this.item, required this.revealed, required this.showMeaning, required this.low});
  final ProverbItem item;
  final bool revealed;
  final bool showMeaning;

  /// Leaves more room below it.
  final bool low;

  @override
  Widget build(BuildContext context) {
    final color = CategoryLook.of(item.region).color;
    return Padding(
      // The picture on the card leans out over it.
      padding: const EdgeInsets.only(top: 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: low ? fitted(context, 256, 340) : fitted(context, 316, 400)),
        child: TopicCard(
          color: color,
          label: CategoryLook.nameIn(item.regionLabel),
          art: GameArt.proverb,
          artHigh: 74,
          fit: CardFit.shrink,
          padding: EdgeInsets.fromLTRB(14, fitted(context, 10, 16), 14, fitted(context, 10, 16)),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: ShrinkToFit(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.start,
                    style: AppText.question.copyWith(fontSize: fitted(context, 28, 32)),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  if (revealed)
                    Text(
                      item.end,
                      style: AppText.logo.copyWith(fontSize: fitted(context, 38, 44), color: color, height: 1.4),
                      textAlign: TextAlign.center,
                    ).animate().fadeIn(duration: 250.ms).scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms)
                  else
                    _Gap(color: color),
                  if (showMeaning)
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          child: CustomPaint(size: const Size(150, 9), painter: _Stitch(color)),
                        ),
                        Text(
                          item.meaning,
                          style: AppText.body.copyWith(color: AppColors.ink, fontSize: 18),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ).animate().fadeIn().slideY(begin: .3),
                ],
              ),
            ),
          ),
        ),
      ),
    ).animate().fadeIn(duration: 250.ms).slideX(begin: -.15, curve: Curves.easeOutCubic);
  }
}

/// The place that the end of the proverb is missing from.
class _Gap extends StatelessWidget {
  const _Gap({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withValues(alpha: .45), width: 2.5),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(34, 2, 34, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 22,
        children: [
          for (var i = 0; i < 3; i++)
            Text(
              '؟',
              style: AppText.logo.copyWith(fontSize: 38, height: 1.3, color: color),
            ).animate(onPlay: (c) => c.repeat(reverse: true), delay: (160 * i).ms).moveY(begin: 2, end: -4, duration: 480.ms, curve: Curves.easeInOut),
        ],
      ),
    ),
  );
}

/// A short woven line between two texts.
class _Stitch extends CustomPainter {
  const _Stitch(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => Sadu.strip(canvas, Offset.zero & size, color.withValues(alpha: .55));

  @override
  bool shouldRepaint(_Stitch old) => old.color != color;
}
