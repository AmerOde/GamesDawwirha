import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cases/case_file.dart';
import '../../cases/cases_screen.dart';
import '../../core/nav.dart';
import '../../core/theme.dart';
import '../../daily/daily_puzzle.dart';
import '../../daily/daily_screen.dart';
import '../../online/online_screen.dart';
import '../../online/online_setup.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/night_background.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../players/players_screen.dart';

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
        scene: GameScene.majlis,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              children: [
                const SizedBox(height: 16),
                // Shrinks on short screens so the buttons below always fit.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _Logo(),
                        const SizedBox(height: 18),
                        SpeechBubble(text: _greeting)
                            .animate(delay: 900.ms)
                            .fadeIn(duration: 300.ms)
                            .scale(
                              begin: const Offset(.6, .6),
                              alignment: Alignment.bottomRight,
                              curve: Curves.elasticOut,
                              duration: 700.ms,
                            ),
                        const SizedBox(height: 4),
                        const Salloum(
                          mood: HostMood.happy,
                          size: 180,
                        ).animate(delay: 500.ms).slideY(begin: .6, curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                BigButton(
                  label: 'ابدأ السهرة',
                  icon: Icons.local_fire_department_rounded,
                  onPressed: () => pushScreen(context, const PlayersScreen()),
                ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.04, duration: 900.ms, curve: Curves.easeInOut),
                const SizedBox(height: 8),
                const Text('من 3 لـ10 لاعبين • جوال واحد يدور بينكم', style: AppText.small),
                // Online rooms need Firebase (or a dev build with rooms in memory).
                if (onlineAvailable)
                  TextButton(
                    onPressed: () => pushScreen(context, const OnlineScreen()),
                    child: Text(
                      '🌐 أصحابك بعيدين؟ العبوا عن بعد',
                      style: AppText.button.copyWith(fontSize: 18, color: AppColors.turquoise),
                    ),
                  ),
                const SizedBox(height: 12),
                // For playing alone: the daily puzzle and the case files.
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: const _DailyButton().animate(delay: 700.ms).fadeIn().slideY(begin: .4)),
                      const SizedBox(width: 10),
                      Expanded(child: const _CasesButton().animate(delay: 850.ms).fadeIn().slideY(begin: .4)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 🔍 لغز اليوم, for playing alone: shows the streak, and whether today's
/// puzzle is still waiting.
class _DailyButton extends ConsumerWidget {
  const _DailyButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dailyStoreProvider).value?.stats;
    final today = dayNumber(DateTime.now());
    final done = stats != null && stats.day == today && stats.outcome != DailyOutcome.playing;
    final streak = stats?.streakOn(today) ?? 0;
    return _ModeCard(
      emoji: '🔍',
      art: GameArt.daily,
      title: 'لغز اليوم',
      subtitle: done ? 'حلّيته ✅ تعال بكرة' : 'لحالك؟ حلّ لغز',
      color: AppColors.turquoise,
      active: !done,
      chip: streak > 0 ? InfoChip(text: '🔥 $streak', color: AppColors.orange) : null,
      onTap: () async {
        await pushScreen(context, const DailyScreen());
        // Back from the puzzle: refresh the streak and the "done" mark.
        ref.invalidate(dailyStoreProvider);
      },
    );
  }
}

/// 🕵️ قضايا سلّوم: short mysteries, alone or with the group.
class _CasesButton extends ConsumerWidget {
  const _CasesButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(caseStoreProvider).value?.progress;
    final n = ref.watch(casesProvider).value?.length ?? 0;
    final solved = p?.stars.length ?? 0;
    return _ModeCard(
      emoji: '🕵️',
      art: GameArt.mystery,
      title: 'قضايا سلّوم',
      subtitle: solved == 0 ? 'اكشف الكذّاب' : 'خلّصت $solved من $n',
      color: AppColors.coral,
      active: n == 0 || solved < n,
      chip: (p?.total ?? 0) > 0 ? InfoChip(text: '⭐ ${p!.total}', color: AppColors.gold) : null,
      onTap: () async {
        await pushScreen(context, const CasesScreen());
        ref.invalidate(caseStoreProvider);
      },
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.emoji,
    this.art,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.active,
    required this.onTap,
    this.chip,
  });
  final String emoji;
  final String? art;
  final String title;
  final String subtitle;
  final Color color;
  final bool active;
  final VoidCallback onTap;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: active ? color : Colors.white24, width: 2.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GameIcon(emoji: emoji, asset: art, size: 28),
                const Spacer(),
                ?chip,
                if (chip == null && active)
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: color,
                    size: 20,
                  ).animate(onPlay: (c) => c.repeat(reverse: true)).moveX(begin: 0, end: -6, duration: 600.ms),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, style: AppText.button.copyWith(fontSize: 20, color: AppColors.cream)),
            ),
            Text(subtitle, style: AppText.small.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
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
