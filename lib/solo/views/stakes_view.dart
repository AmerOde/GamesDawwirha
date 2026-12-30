import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/round_widgets.dart';
import '../../game/game_controller.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../../widgets/rule_row.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

/// Before the last round: how much the player puts on winning it. What he puts
/// on it lies there in an envelope until it is over.
class StakesView extends ConsumerStatefulWidget {
  const StakesView({super.key});

  @override
  ConsumerState<StakesView> createState() => _StakesViewState();
}

class _StakesViewState extends ConsumerState<StakesView> with SoloTable {
  int? _amount;
  late final _choices = game.mine <= 0 ? const [0] : GameController.betChoices(game.mine);

  @override
  void initState() {
    super.initState();
    if (_choices.length == 1) _amount = 0;
    say(SoloLines.stake, HostMood.cheeky);
    Sfx.instance.play(Sound.paper);
  }

  void _seal() {
    Sfx.instance
      ..play(Sound.stamp)
      ..medium();
    solo.stake(_amount!);
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: NightBackground(
      scene: GameScene.camp,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 8),
              SoloBar(game: game, mine: game.mine, his: game.his),
              Expanded(
                child: Middle(
                  children: [
                    const GameIcon(
                      emoji: '💰',
                      asset: GameArt.bet,
                      size: 84,
                    ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms),
                    const ShowTitle('الرهان', size: 54),
                    const SizedBox(height: 4),
                    _last(),
                    const SizedBox(height: 12),
                    const RuleList(
                      children: [RuleRow('تفوز بالجولة الأخيرة؟ تكسب رهانك', number: 1, size: 18), RuleRow('تخسرها؟ يروح عليك', number: 2, size: 18)],
                    ),
                    const SizedBox(height: 16),
                    _his(),
                    const SizedBox(height: 16),
                    if (_choices.length == 1)
                      Text(
                        'ما عندك نقاط تراهن فيها… يعني ما عندك شي تخسره 😉',
                        style: AppText.body.copyWith(color: AppColors.cream),
                        textAlign: TextAlign.center,
                      )
                    else ...[
                      Text('كم تراهن؟ (عندك ${game.mine})', style: AppText.body.copyWith(color: AppColors.sand)),
                      const SizedBox(height: 8),
                      Row(spacing: 10, children: [for (final a in _choices) Expanded(child: _choice(a))]),
                    ],
                  ],
                ),
              ),
              HostRow(mood: mood, line: line, size: fitted(context, 84, 100)),
              const SizedBox(height: 12),
              BigButton(
                label: 'اختم رهاني',
                icon: Icons.lock_rounded,
                color: AppColors.gold,
                textColor: AppColors.ink,
                onPressed: _amount == null ? null : _seal,
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _last() {
    final round = game.round;
    return Slab(
      look: SlabLook.of(AppColors.orange, text: Colors.white),
      radius: 19,
      depth: 4,
      padding: const EdgeInsetsDirectional.fromSTEB(10, 3, 16, 3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 8,
          children: [
            ArtImage(round.art, width: 34, height: 34),
            Text('${round.label} • كل النقاط دبل', style: AppText.button.copyWith(fontSize: 20, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _his() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 10,
    children: [
      SideFace(game, Side.him, size: 50),
      const ArtImage(envelopeArt, height: 52).restless((a) => a.rotate(begin: -.012, end: .012, duration: 700.ms, curve: Curves.easeInOut)),
      Text('رهان سلّوم مختوم 🤫', style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
    ],
  );

  Widget _choice(int a) {
    final on = _amount == a, all = a == game.mine;
    return PressSlab(
      key: ValueKey('stake-$a'),
      look: on ? SlabLook.gold : (all ? SlabLook.of(const Color(0xFFC8324F), text: Colors.white) : SlabLook.violet),
      radius: 20,
      depth: 6,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      onTap: () => setState(() => _amount = a),
      child: SizedBox(
        height: 52,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Text(a == 0 ? '0' : '$a', style: AppText.big.copyWith(fontSize: 26, height: 1.2, color: on ? AppColors.ink : Colors.white)),
              Text(
                a == 0 ? 'ولا شي' : (all ? 'كله! 🔥' : 'نقطة'),
                style: AppText.small.copyWith(fontSize: 15, height: 1.2, color: on ? AppColors.ink : AppColors.cream),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
