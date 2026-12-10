import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/gold_panel.dart';
import '../../widgets/night_background.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../engine/scoring.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import 'play_screen.dart';

/// After a level: stars, score, time, accuracy, the XP earned, and where to go next.
class HarbouqResultScreen extends ConsumerStatefulWidget {
  const HarbouqResultScreen({super.key, required this.game, required this.level, required this.result, required this.reward});
  final HarbouqGame game;
  final int level;
  final LevelResult result;
  final LevelReward reward;

  @override
  ConsumerState<HarbouqResultScreen> createState() => _HarbouqResultScreenState();
}

class _HarbouqResultScreenState extends ConsumerState<HarbouqResultScreen> {
  late final HarbouqEvent _event = switch (widget.result.stars) {
    3 => HarbouqEvent.levelPerfect,
    0 => HarbouqEvent.levelFailed,
    _ => HarbouqEvent.levelPassed,
  };
  late final _line = HarbouqLines.line(_event);

  @override
  void initState() {
    super.initState();
    Sfx.instance
      ..play(widget.result.passed ? Sound.win : Sound.wrong)
      ..heavy();
  }

  String get _time {
    final s = (widget.result.ms / 1000).round();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final levels = ref.watch(harbouqLevelsProvider(widget.game)).value;
    final hasNext = levels != null && widget.level + 1 < levels.length;
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    GameIconButton(icon: Icons.home_rounded, tooltip: 'عالم حربوق', onPressed: () => Navigator.of(context).pop()),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${widget.game.title} • المرحلة ${widget.level + 1}',
                        style: AppText.button.copyWith(fontSize: 18, color: AppColors.cream),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        _Stars(stars: r.stars),
                        Text(
                          r.stars == 3
                              ? 'مبروك! ما فاتك شي'
                              : r.passed
                              ? 'عديت المرحلة!'
                              : 'ما عدّيتها هالمرة',
                          style: AppText.title.copyWith(fontSize: 32, color: r.passed ? AppColors.gold : AppColors.cream),
                        ).animate(delay: 500.ms).fadeIn().scale(begin: const Offset(.7, .7)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: StatTile(icon: '🎯', label: 'الدقة', value: '${(r.accuracy * 100).round()}٪'),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(icon: '⏱️', label: 'الوقت', value: _time),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: StatTile(icon: '🏆', label: 'النقاط', value: '${r.score}'),
                            ),
                          ],
                        ).animate(delay: 700.ms).fadeIn().slideY(begin: .2),
                        const SizedBox(height: 10),
                        GoldPanel(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _Count(label: 'صح', value: r.correct, color: AppColors.turquoise),
                                  _Count(label: 'غلط', value: r.wrong, color: AppColors.coral),
                                  _Count(label: 'تلميحات', value: r.hints, color: AppColors.gold),
                                ],
                              ),
                              const Divider(color: Colors.white24, height: 20),
                              Text('مكافآتك', style: AppText.big.copyWith(fontSize: 20, color: AppColors.gold)),
                              const SizedBox(height: 6),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _Reward(text: '\u2066+${widget.reward.xp} XP\u2069', color: AppColors.turquoise),
                                  if (widget.reward.newStars > 0) _Reward(text: '+${widget.reward.newStars} ⭐', color: AppColors.gold),
                                  if (widget.reward.newBest && widget.reward.firstClear == false && r.passed)
                                    const _Reward(text: '🏅 أفضل نتيجة', color: AppColors.orange),
                                  if (widget.reward.levelUp != null)
                                    _Reward(text: '⬆️ مستواك صار ${widget.reward.levelUp}', color: const Color(0xFFB57CFF)),
                                ],
                              ),
                            ],
                          ),
                        ).animate(delay: 900.ms).fadeIn().slideY(begin: .2),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: SpeechBubble(text: _line, maxWidth: 400)),
                            Harbouq(mood: HarbouqLines.mood(_event), size: 100),
                          ],
                        ).animate(delay: 1100.ms).fadeIn(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (r.passed && hasNext)
                  BigButton(
                    label: 'المرحلة الجاية',
                    icon: Icons.fast_forward_rounded,
                    color: const Color(0xFF3FBF6B),
                    onPressed: () => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: widget.level + 1)),
                  ),
                const SizedBox(height: 8),
                BigButton(
                  label: 'إعادة اللعب',
                  icon: Icons.replay_rounded,
                  color: r.passed && hasNext ? const Color(0xFF5A3274) : AppColors.orange,
                  height: 56,
                  onPressed: () => replaceScreen(context, HarbouqPlayScreen(game: widget.game, level: widget.level)),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == 1 ? 18 : 0),
            child: ColorFiltered(
              // Stars not earned are dark silhouettes.
              colorFilter: ColorFilter.mode(i < stars ? Colors.transparent : const Color(0xCC1E1440), BlendMode.srcATop),
              child: Text('⭐', style: TextStyle(fontSize: i == 1 ? 70 : 54)),
            ).animate(delay: (250 + 250 * i).ms).scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 700.ms),
          ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: AppText.big.copyWith(fontSize: 26, color: color, height: 1.1)),
          Text(label, style: AppText.small),
        ],
      ),
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        style: AppText.button.copyWith(fontSize: 17, color: AppColors.cream),
      ),
    );
  }
}
