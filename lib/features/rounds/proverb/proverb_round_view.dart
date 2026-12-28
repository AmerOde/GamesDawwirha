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
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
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
                    _Dots(count: _items.length, index: _i),
                  ],
                ),
                SizedBox(height: fitted(context, 10, 18)),
                _ProverbCard(key: ValueKey(_i), item: _p, revealed: _stage != _Stage.ask, showMeaning: _showMeaning),
                const SizedBox(height: 12),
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

  Widget _actions(GameState g) {
    switch (_stage) {
      case _Stage.ask:
        return Center(
          child: Text(
            widget.game.roster.length == 1 ? '🗣️ كمّله بصوت عالي!' : '🗣️ أسرع واحد يكمّل!',
            style: AppText.big.copyWith(fontSize: 30),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.06, duration: 600.ms),
        );
      case _Stage.revealed:
        return PlayerGrid(
          players: g.roster,
          itemBuilder: (p, avatar) => PlayerPick(player: p, size: avatar * .8, onTap: () => _judge(p)),
        );
      case _Stage.judged:
        return Middle(
          children: [
            if (_winner != null) ...[
              PlayerAvatar(
                emoji: _winner!.emoji,
                avatar: _winner!.avatar,
                color: _winner!.color,
                size: 84,
                glow: true,
                ring: AppColors.gold,
              ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
              // Separate texts: a Latin name next to "+150" scrambles the bidi order.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_winner!.name, style: AppText.logo.copyWith(fontSize: 36, color: _winner!.color)),
                    const SizedBox(width: 12),
                    Text(
                      '+${PartyNumbers.proverbPoints * widget.game.multiplier}',
                      textDirection: TextDirection.ltr,
                      style: AppText.logo.copyWith(fontSize: 36, color: AppColors.gold),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: .4),
            ] else
              const Salloum(mood: HostMood.facepalm, size: 130).animate().shake(),
            const SizedBox(height: 10),
            if (!_showMeaning)
              OutlinedButton.icon(
                onPressed: () {
                  Sfx.instance.play(Sound.pop);
                  setState(() => _showMeaning = true);
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.turquoise, width: 2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                icon: const GameIcon(emoji: '💡', asset: GameArt.bulb, size: 25),
                label: Text('اشرح المثل', style: AppText.button.copyWith(color: AppColors.turquoise, fontSize: 20)),
              ),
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
  const _ProverbCard({super.key, required this.item, required this.revealed, required this.showMeaning});
  final ProverbItem item;
  final bool revealed;
  final bool showMeaning;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(maxHeight: fitted(context, 300, 380)),
      padding: EdgeInsets.fromLTRB(20, fitted(context, 14, 20), 20, fitted(context, 16, 24)),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.gold, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: ShrinkToFit(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                decoration: BoxDecoration(color: AppColors.orange.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
                child: Text(item.regionLabel, style: AppText.small.copyWith(color: const Color(0xFFA2501A))),
              ),
              const SizedBox(height: 10),
              Text(
                item.start,
                style: AppText.question.copyWith(fontSize: fitted(context, 28, 32)),
                textAlign: TextAlign.center,
              ),
              if (revealed) ...[
                const SizedBox(height: 6),
                Text(
                  item.end,
                  style: AppText.logo.copyWith(fontSize: fitted(context, 38, 44), color: const Color(0xFFD9822B), height: 1.4),
                  textAlign: TextAlign.center,
                ).animate().fadeIn(duration: 250.ms).scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
              ],
              if (showMeaning) ...[
                const Divider(height: 22, color: Color(0x33000000)),
                Text(
                  '💡 ${item.meaning}',
                  style: AppText.body.copyWith(color: AppColors.ink, fontSize: 18),
                  textAlign: TextAlign.center,
                ).animate().fadeIn().slideY(begin: .3),
              ],
            ],
          ),
        ),
      ),
    ).animate().fadeIn(duration: 250.ms).slideX(begin: -.15, curve: Curves.easeOutCubic);
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 22 : 10,
            height: 10,
            decoration: BoxDecoration(
              color: i < index ? AppColors.turquoise : (i == index ? AppColors.gold : Colors.white24),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
      ],
    );
  }
}
