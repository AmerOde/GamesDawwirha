import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/night_background.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import 'pass_phone_screen.dart';
import 'prototype_game.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _greeting = HostLines.pick(HostLines.greeting);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Text('نموذج أولي • 0.1', style: AppText.small),
                ),
                const Spacer(flex: 2),
                const _Logo(),
                const Spacer(flex: 2),
                SpeechBubble(text: _greeting)
                    .animate(delay: 900.ms)
                    .fadeIn(duration: 300.ms)
                    .scale(begin: const Offset(.6, .6), alignment: Alignment.bottomRight, curve: Curves.elasticOut, duration: 700.ms),
                const SizedBox(height: 4),
                const Salloum(
                  mood: HostMood.happy,
                  size: 190,
                ).animate(delay: 500.ms).slideY(begin: .6, curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
                const Spacer(flex: 3),
                BigButton(
                  label: 'ابدأ السهرة',
                  icon: Icons.local_fire_department_rounded,
                  onPressed: () {
                    final game = PrototypeGame();
                    goTo(context, PassPhoneScreen(game: game));
                  },
                ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.04, duration: 900.ms, curve: Curves.easeInOut),
                const SizedBox(height: 14),
                const Text('3 لاعبين تجريبيين • 6 أسئلة', style: AppText.small),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The دوّرها wordmark: gold-to-orange, with a turning "pass it around" ring.
/// Animated as a whole word, never per letter, so Arabic shaping stays intact.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // Dashed ring that keeps turning: the phone going round the majlis.
            CustomPaint(
              size: const Size.square(230),
              painter: _RingDashes(),
            ).animate(onPlay: (c) => c.repeat()).rotate(duration: 14.seconds),
            ShaderMask(
                  shaderCallback: (r) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.gold, AppColors.orange],
                  ).createShader(r),
                  child: const Text('دوّرها', style: AppText.logo, textAlign: TextAlign.center),
                )
                .animate()
                .scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 1100.ms)
                .fadeIn(duration: 200.ms)
                .then(delay: 400.ms)
                .shimmer(duration: 1400.ms, color: Colors.white70),
          ],
        ),
        const Text('ألعاب الجمعات', style: AppText.big).animate(delay: 600.ms).fadeIn().slideY(begin: .5),
      ],
    );
  }
}

class _RingDashes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()
      ..color = AppColors.turquoise.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const n = 18;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * 3.14159 / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: size.width / 2 - 4), a, .16, false, p);
    }
    // Three little "players" dots riding the ring.
    for (final (i, col) in [(0, AppColors.orange), (6, AppColors.gold), (12, AppColors.turquoise)]) {
      final a = i * 2 * 3.14159 / n + .08;
      final r = size.width / 2 - 4;
      canvas.drawCircle(c + Offset.fromDirection(a, r), 9, Paint()..color = col);
      canvas.drawCircle(
        c + Offset.fromDirection(a, r),
        9,
        Paint()
          ..color = AppColors.nightTop
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
