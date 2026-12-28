import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cases/case_file.dart';
import '../../content/release/content_control.dart';
import '../../core/nav.dart';
import '../../core/numbers.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../daily/daily_puzzle.dart';
import '../../daily/daily_screen.dart';
import '../../harbouq/engine/progress.dart';
import '../../harbouq/host/harbouq.dart';
import '../../harbouq/screens/world_screen.dart';
import '../../online/online_screen.dart';
import '../../online/online_setup.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../players/players_screen.dart';
import '../settings/settings_screen.dart';
import 'home_notices.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final _greeting = HostLines.pick(HostLines.greeting);

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    // Both are said here only, so that nobody is thrown out of a game. A page
    // in a browser is always the newest there is.
    final closed = remote.maintenance;
    final old = closed == null && remote.tooOld && !kIsWeb;
    final (line, mood) = switch (closed) {
      final m? => (m.line, HostMood.thinking),
      null when old => ('نزلت نسخة جديدة من دوّرها! حدّثوها ونكمّل السهرة 🎉', HostMood.pointing),
      null => (_greeting, HostMood.happy),
    };
    return Scaffold(
      body: NightBackground(
        scene: GameScene.majlis,
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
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
                            SpeechBubble(key: ValueKey(line), text: line, delay: 1100.ms)
                                .animate(delay: 900.ms)
                                .fadeIn(duration: 300.ms)
                                .scale(begin: const Offset(.6, .6), alignment: Alignment.bottomRight, curve: Curves.elasticOut, duration: 700.ms),
                            const SizedBox(height: 4),
                            Salloum(mood: mood, size: 180).animate(delay: 500.ms).slideY(begin: .6, curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (closed != null)
                      ClosedNotice(closed).animate(delay: 300.ms).fadeIn().slideY(begin: .4)
                    else if (old)
                      UpdateNotice(remote.updateLink).animate(delay: 300.ms).fadeIn().slideY(begin: .4)
                    else
                      ..._play(remote),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              if (ref.watch(triedReleaseProvider) case final number?) Positioned(top: 14, left: 60, right: 60, child: Center(child: TryoutNotice(number))),
              const PositionedDirectional(top: 8, end: 8, child: _MuteButton()),
              PositionedDirectional(
                top: 8,
                start: 8,
                child: GameIconButton(
                  icon: Icons.settings_rounded,
                  tooltip: 'الإعدادات والخصوصية',
                  size: 44,
                  onPressed: () => pushScreen(context, const SettingsScreen()),
                ).animate(delay: 1200.ms).fadeIn(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Everything there is to play now.
  List<Widget> _play(Remote remote) {
    final daily = remote.isOn(Part.daily), harbouq = remote.isOn(Part.harbouq);
    return [
      if (remote.event case final event?) ...[
        EventCard(event).animate(delay: 400.ms).fadeIn().slideY(begin: .4, curve: Curves.easeOutBack),
        const SizedBox(height: 12),
      ],
      BigButton(label: 'ابدأ السهرة', icon: Icons.local_fire_department_rounded, shine: true, onPressed: () => pushScreen(context, const PlayersScreen()))
          .animate()
          .fadeIn(delay: 300.ms)
          .slideY(begin: .5, curve: Curves.easeOutBack, duration: 600.ms)
          .then()
          .animate(onPlay: (c) => c.repeat(reverse: true))
          .scaleXY(begin: 1, end: 1.025, duration: 1100.ms, curve: Curves.easeInOut),
      const SizedBox(height: 8),
      const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('لحالك أو مع الشلّة لين ${PartyNumbers.maxPlayers} • جوال واحد يدور بينكم', style: AppText.small),
      ),
      // Online rooms need Firebase (or a dev build with rooms in memory).
      if (onlineAvailable && remote.isOn(Part.online))
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: PressScale(
            onTap: () => pushScreen(context, const OnlineScreen()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.turquoise.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: AppColors.turquoise.withValues(alpha: .7), width: 1.5),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('🌐 أصحابك بعيدين؟ العبوا عن بعد', style: AppText.button.copyWith(fontSize: 17, color: AppColors.turquoise)),
              ),
            ),
          ),
        ).animate(delay: 600.ms).fadeIn(),
      // For playing alone: سلّوم's daily puzzle and حربوق's world.
      if (daily || harbouq) ...[
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (daily) Expanded(child: const _DailyButton().animate(delay: 700.ms).fadeIn().slideY(begin: .4)),
              if (daily && harbouq) const SizedBox(width: 10),
              if (harbouq) Expanded(child: const _HarbouqButton().animate(delay: 850.ms).fadeIn().slideY(begin: .4)),
            ],
          ),
        ),
      ],
    ];
  }
}

/// Sound on or off, remembered between launches.
class _MuteButton extends StatelessWidget {
  const _MuteButton();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: Sfx.instance.mutedNotifier,
      builder: (context, muted, _) => GameIconButton(
        icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        tooltip: muted ? 'شغّل الصوت' : 'اكتم الصوت',
        size: 44,
        onPressed: () async {
          await Sfx.instance.setMuted(!muted);
          Sfx.instance.play(Sound.pop);
        },
      ),
    ).animate(delay: 1200.ms).fadeIn();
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

/// 🔍 عالم حربوق: eight brain games for playing alone, with levels, stars and XP.
class _HarbouqButton extends ConsumerWidget {
  const _HarbouqButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(harbouqStoreProvider).value?.progress;
    final caseStars = ref.watch(caseStoreProvider).value?.progress.total ?? 0;
    return _ModeCard(
      emoji: '🕵️',
      art: HarbouqMood.investigate.asset,
      title: 'عالم حربوق',
      subtitle: p == null || p.xp == 0 ? 'تحديات ذكاء لحالك' : 'مستواك ${p.playerLevel} • ⭐ ${p.totalStars + caseStars}',
      color: AppColors.gold,
      active: true,
      onTap: () async {
        await pushScreen(context, const HarbouqWorldScreen());
        ref.invalidate(harbouqStoreProvider);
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
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(
          // Tinted glass in the card's own color, glowing when it has
          // something waiting.
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: active ? .26 : .1),
              const Color(0xFF1E1440).withValues(alpha: .7),
            ],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: active ? color : Colors.white24, width: 2.5),
          boxShadow: [if (active) BoxShadow(color: color.withValues(alpha: .35), blurRadius: 18, spreadRadius: -2)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GameIcon(emoji: emoji, asset: art, size: 38),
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
            // One line each, or the card would keep room for the two they
            // would take if they didn't shrink.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, maxLines: 1, style: AppText.button.copyWith(fontSize: 20, color: AppColors.cream)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(subtitle, maxLines: 1, style: AppText.small.copyWith(fontSize: 14)),
            ),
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
            // Warm lamp glow behind the word, breathing slowly.
            SizedBox.square(
              dimension: 230,
              child: OverflowBox(
                maxWidth: 320,
                maxHeight: 320,
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [AppColors.orange.withValues(alpha: .45), AppColors.orange.withValues(alpha: 0)]),
                  ),
                ),
              ),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: .85, end: 1.05, duration: 2400.ms, curve: Curves.easeInOut),
            // Dashed ring that keeps turning: the phone going round the majlis.
            CustomPaint(size: const Size.square(230), painter: _RingDashes()).animate(onPlay: (c) => c.repeat()).rotate(duration: 14.seconds),
            ShaderMask(
                  shaderCallback: (r) =>
                      const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.gold, AppColors.orange]).createShader(r),
                  child: Text(
                    'دوّرها',
                    style: AppText.logo.copyWith(
                      shadows: const [
                        Shadow(color: Color(0xFF7A2E10), offset: Offset(0, 5)),
                        Shadow(color: Colors.black54, blurRadius: 18),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
                .animate()
                .scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 1100.ms)
                .fadeIn(duration: 200.ms)
                .then(delay: 400.ms)
                .shimmer(duration: 1400.ms, color: Colors.white70)
                // Then a slow float, with a fresh glint now and then.
                .then()
                .animate(onPlay: (c) => c.repeat())
                .moveY(begin: 0, end: -6, duration: 1600.ms, curve: Curves.easeInOut)
                .then()
                .moveY(begin: 0, end: 6, duration: 1600.ms, curve: Curves.easeInOut)
                .shimmer(delay: 400.ms, duration: 1200.ms, color: Colors.white60),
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
