import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cases/case_file.dart';
import '../../content/release/content_control.dart';
import '../../core/music.dart';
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
import '../../widgets/show_time.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../players/players_screen.dart';
import '../settings/settings_screen.dart';
import 'home_notices.dart';
import 'home_stage.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with TickerProviderStateMixin {
  late var _greeting = HostLines.pick(HostLines.greeting);

  /// Of the entrance, in milliseconds. It comes once, when the app starts.
  static const _whole = 1900.0;
  late final AnimationController _clock = AnimationController(
    vsync: this,
    upperBound: _whole,
    duration: Duration(milliseconds: _whole.round()),
  )..addListener(() => _cues.at(_clock.value));
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  final _stage = GlobalKey();
  Timer? _late;

  /// A page in a browser may not make a sound before it is touched.
  late final _cues = Cues([
    if (!kIsWeb) ...[(HomeStage.comes.round(), () => Sfx.instance.play(Sound.whoosh)), (HomeStage.crowned.round(), () => Sfx.instance.play(Sound.star3))],
    (
      HomeStage.hit.round(),
      () {
        if (!kIsWeb) Sfx.instance.play(Sound.slam);
        Sfx.instance.medium();
        _sparks();
      },
    ),
    (_whole.round() - 100, Music.instance.begin),
  ]);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_clock.value > 0 || _late != null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(_whole + 1);
      _clock.value = _whole;
      Music.instance.begin();
    } else {
      // Nobody waits long for a picture.
      _late = Timer(const Duration(milliseconds: 500), _begin);
    }
  }

  void _begin() {
    _late?.cancel();
    if (_clock.value == 0 && !_clock.isAnimating) _clock.forward();
  }

  @override
  void dispose() {
    _late?.cancel();
    _clock.dispose();
    _hop.dispose();
    super.dispose();
  }

  /// Off the plaque, where the word hits it.
  void _sparks() {
    final box = _stage.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Juice.burst(context, box.localToGlobal(Offset(box.size.width / 2, box.size.height * .8)), count: 34, spread: 210);
  }

  /// He has something else to say.
  void _again() {
    Sfx.instance
      ..play(Sound.pop)
      ..light();
    setState(() => _greeting = HostLines.pick(HostLines.greeting));
    if (!MediaQuery.disableAnimationsOf(context)) _hop.forward(from: 0);
  }

  /// Comes up from below, [at] on the clock of the entrance.
  Widget _comes(double at, Widget child) => AnimatedBuilder(
    animation: _clock,
    child: child,
    builder: (_, child) {
      final t = span(_clock.value, at, at + 360);
      return Opacity(
        opacity: span(t, 0, .5),
        child: Transform.translate(offset: Offset(0, 46 * (1 - Curves.easeOutBack.transform(t))), child: child),
      );
    },
  );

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
      null => (_greeting, null),
    };
    return Scaffold(
      body: NightBackground(
        scene: GameScene.majlis,
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  // Smaller on short screens, so the buttons below always fit.
                  Expanded(
                    child: SizedBox(
                      key: _stage,
                      width: double.infinity,
                      child: HomeStage(line: line, mood: mood, clock: _clock, hop: _hop, onReady: _begin, onTap: _again),
                    ),
                  ),
                  const SizedBox(height: 10),
                  RepaintBoundary(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        children: closed != null
                            ? [_comes(640, ClosedNotice(closed))]
                            : old
                            ? [_comes(640, UpdateNotice(remote.updateLink))]
                            : _play(remote),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
              if (ref.watch(triedReleaseProvider) case final number?) Positioned(top: 14, left: 60, right: 60, child: Center(child: TryoutNotice(number))),
              PositionedDirectional(top: 8, end: 8, child: _comes(1100, const _MuteButton())),
              PositionedDirectional(
                top: 8,
                start: 8,
                child: _comes(
                  1100,
                  GameIconButton(
                    icon: Icons.settings_rounded,
                    tooltip: 'الإعدادات والخصوصية',
                    size: 44,
                    onPressed: () => pushScreen(context, const SettingsScreen()),
                  ),
                ),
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
      if (remote.event case final event?) ...[_comes(600, EventCard(event)), const SizedBox(height: 12)],
      _comes(
        640,
        // It never stands still. What is around it does.
        RepaintBoundary(
          child: BigButton(
            label: 'ابدأ السهرة',
            icon: Icons.local_fire_department_rounded,
            height: 74,
            title: true,
            shine: true,
            onPressed: () => pushScreen(context, const PlayersScreen()),
          ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.025, duration: 1100.ms, curve: Curves.easeInOut),
        ),
      ),
      const SizedBox(height: 8),
      _comes(
        780,
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('لحالك أو مع الشلّة لين ${PartyNumbers.maxPlayers} • جوال واحد يدور بينكم', style: AppText.small),
        ),
      ),
      // Online rooms need Firebase (or a dev build with rooms in memory).
      if (onlineAvailable && remote.isOn(Part.online))
        _comes(
          840,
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
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.public_rounded, color: AppColors.turquoise, size: 22),
                      const SizedBox(width: 7),
                      Text('أصحابك بعيدين؟ العبوا عن بعد', style: AppText.button.copyWith(fontSize: 17, color: AppColors.turquoise)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      // For playing alone: سلّوم's daily puzzle and حربوق's world.
      if (daily || harbouq) ...[
        const SizedBox(height: 24),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (daily) Expanded(child: _comes(920, const _DailyButton())),
              if (daily && harbouq) const SizedBox(width: 10),
              if (harbouq) Expanded(child: _comes(1010, const _HarbouqButton())),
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
      art: HarbouqMood.investigate.asset,
      bust: true,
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

/// Something to play alone. Its picture is bigger than the card.
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.art,
    this.bust = false,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.active,
    required this.onTap,
    this.chip,
  });
  final String art;

  /// The picture ends at a shoulder and a chest. The one is at the edge of the
  /// card, the other fades out.
  final bool bust;
  final String title;
  final String subtitle;
  final Color color;
  final bool active;
  final VoidCallback onTap;
  final Widget? chip;

  static const _art = 78.0;
  static const _fade = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0x00FFFFFF)], stops: [.76, .98]);

  @override
  Widget build(BuildContext context) {
    final picture = Image.asset(
      art,
      width: _art,
      height: _art,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      cacheHeight: (_art * MediaQuery.devicePixelRatioOf(context)).round(),
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const SizedBox(),
    );
    return PressScale(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 50, 12, 9),
            decoration: BoxDecoration(
              // Tinted glass in the card's own color, brighter when it has
              // something waiting.
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  color.withValues(alpha: active ? .42 : .14),
                  const Color(0xFF1E1440).withValues(alpha: .82),
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: active ? color : Colors.white24, width: 2.5),
              boxShadow: [if (active) BoxShadow(color: color.withValues(alpha: .35), blurRadius: 18, spreadRadius: -2)],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // One line each, or the card would keep room for the two they
                // would take if they didn't shrink.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title, maxLines: 1, style: AppText.button.copyWith(fontSize: 21, height: 1.25, color: AppColors.cream)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(subtitle, maxLines: 1, style: AppText.small.copyWith(fontSize: 14)),
                ),
              ],
            ),
          ),
          PositionedDirectional(
            top: 50 - _art,
            end: bust ? 2.5 : 8,
            child: bust ? ShaderMask(blendMode: BlendMode.dstIn, shaderCallback: _fade.createShader, child: picture) : picture,
          ),
          if (chip != null) PositionedDirectional(top: 9, start: 10, child: chip!),
        ],
      ),
    );
  }
}
