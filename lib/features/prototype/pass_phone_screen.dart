import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/night_background.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import 'prototype_game.dart';
import 'question_screen.dart';

/// "سلّم الجوال لـ…": the hand-off screen between turns.
class PassPhoneScreen extends StatefulWidget {
  const PassPhoneScreen({super.key, required this.game});
  final PrototypeGame game;

  @override
  State<PassPhoneScreen> createState() => _PassPhoneScreenState();
}

class _PassPhoneScreenState extends State<PassPhoneScreen> {
  late final _player = widget.game.currentPlayer;
  late final _line = HostLines.pick(HostLines.passPhone, _player.name);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        glow: _player.color,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 16),
                _ScoreStrip(game: widget.game),
                const Spacer(flex: 2),
                const Text('سلّم الجوال لـ', style: AppText.big).animate().fadeIn().slideY(begin: -.4),
                const SizedBox(height: 18),
                _Avatar(emoji: _player.emoji, color: _player.color, size: 150)
                    .animate()
                    .scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms)
                    .then()
                    .shake(hz: 3, rotation: .05, duration: 600.ms),
                const SizedBox(height: 10),
                Text(
                  _player.name,
                  style: AppText.logo.copyWith(fontSize: 64, color: _player.color),
                ).animate(delay: 250.ms).fadeIn().scale(begin: const Offset(.6, .6), curve: Curves.easeOutBack),
                const Spacer(flex: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Salloum(mood: HostMood.thinking, size: 110),
                    const SizedBox(width: 8),
                    Expanded(child: SpeechBubble(text: _line, tailOnRight: true)),
                  ],
                ).animate(delay: 500.ms).fadeIn().slideX(begin: .2),
                const Spacer(),
                BigButton(
                  label: 'أنا ${_player.name}، جاهز!',
                  color: AppColors.turquoise,
                  textColor: AppColors.ink,
                  onPressed: () => goTo(context, QuestionScreen(game: widget.game)),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.emoji, required this.color, required this.size});
  final String emoji;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [Color.lerp(color, Colors.white, .35)!, color]),
        border: Border.all(color: AppColors.cream, width: 5),
        boxShadow: [BoxShadow(color: color.withValues(alpha: .6), blurRadius: 40)],
      ),
      alignment: Alignment.center,
      child: Text(emoji, style: TextStyle(fontSize: size * .5)),
    );
  }
}

/// Compact scoreboard so everyone sees the standings between turns.
class _ScoreStrip extends StatelessWidget {
  const _ScoreStrip({required this.game});
  final PrototypeGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final p in game.players)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: p == game.currentPlayer ? .16 : .07),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p == game.currentPlayer ? p.color : Colors.white12, width: 2),
            ),
            child: Text('${p.emoji} ${p.name}  ${p.score}', style: AppText.small.copyWith(color: AppColors.cream)),
          ),
      ],
    );
  }
}
