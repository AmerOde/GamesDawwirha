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
import '../../core/opening.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../daily/daily_puzzle.dart';
import '../../daily/daily_screen.dart';
import '../../game/setup_providers.dart';
import '../../harbouq/engine/progress.dart';
import '../../harbouq/host/harbouq.dart';
import '../../harbouq/screens/world_screen.dart';
import '../../online/online_screen.dart';
import '../../online/online_setup.dart';
import '../../solo/solo_record.dart';
import '../../solo/solo_setup.dart';
import '../../widgets/ahead.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_time.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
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

  /// The room behind it all.
  Future<void>? _scene;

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
    (_whole.round() - 50, _ahead),
  ]);

  /// The faces that the next screen opens with.
  void _ahead() {
    final players = ref.read(rosterProvider), next = ref.read(rosterProvider.notifier).nextPortraits;
    Ahead.read(context, [
      for (final asset in [HostMood.normal.asset, ...next, for (final p in players) p.avatar])
        if (asset != null) smallArtOf(asset),
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scene ??= NightBackground.prepare(context, GameScene.majlis);
    if (_clock.value > 0 || _late != null) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(_whole + 1);
      _clock.value = _whole;
      Music.instance.begin();
    } else {
      // Nobody waits long for a picture. In a browser they are on their way over
      // the net, but the page shows its lights until then.
      _late = Timer(const Duration(milliseconds: kIsWeb ? 4000 : 500), _begin);
    }
  }

  void _begin() {
    if (!mounted) return;
    _late?.cancel();
    Opening.begin();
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
                      child: HomeStage(line: line, mood: mood, clock: _clock, hop: _hop, onReady: () => _scene!.then((_) => _begin()), onTap: _again),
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
    final alone = [
      if (remote.isOn(Part.solo)) const _SoloButton(),
      if (remote.isOn(Part.daily)) const _DailyButton(),
      if (remote.isOn(Part.harbouq)) const _HarbouqButton(),
    ];
    // Online rooms need Firebase (or a dev build with rooms in memory).
    final online = onlineAvailable && remote.isOn(Part.online);
    return [
      if (remote.event case final event?) ...[_comes(600, EventCard(event)), const SizedBox(height: 12)],
      _comes(
        640,
        BigButton(
          label: 'ابدأ السهرة',
          icon: Icons.local_fire_department_rounded,
          height: 74,
          title: true,
          shine: true,
          onPressed: () => pushScreen(context, const PlayersScreen()),
        ).restless((a) => a.scaleXY(begin: 1, end: 1.025, duration: 1100.ms, curve: Curves.easeInOut)),
      ),
      const SizedBox(height: 8),
      _comes(
        780,
        const FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('من ${PartyNumbers.minPlayers} لـ${PartyNumbers.maxPlayers} لاعبين • جوال واحد يدور بينكم', style: AppText.small),
        ),
      ),
      if (online)
        _comes(
          840,
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PressSlab(
              look: SlabLook.of(const Color(0xFF3F63D8), text: Colors.white),
              radius: 19,
              depth: 5,
              onTap: () => pushScreen(context, const OnlineScreen()),
              padding: const EdgeInsetsDirectional.fromSTEB(11, 2, 15, 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 9,
                  children: [
                    const ArtImage(GameArt.chat, height: 31),
                    Text('أصحابك بعيدين؟ العبوا عن بعد', style: AppText.button.copyWith(fontSize: 17.5, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ),
      // For playing alone: against سلّوم, his daily puzzle, and حربوق's world.
      if (alone.isNotEmpty) ...[
        // Their pictures lean out over the edge of the button, not over words.
        SizedBox(height: online ? 27 : 37),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [for (final (i, card) in alone.indexed) Expanded(child: _comes(900 + 70.0 * i, card))],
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

/// ⚔️ تحدّى سلّوم: an evening for one, and how often he was beaten.
class _SoloButton extends ConsumerWidget {
  const _SoloButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(soloRecordProvider), won = record.won;
    return _ModeCard(
      art: const Salloum(mood: HostMood.cool, size: _ModeCard.high),
      title: 'تحدّى سلّوم',
      below: [
        Text(
          won == 0
              ? 'أنت ضده'
              : won == 1
              ? 'فزت عليه مرة'
              : 'فزت عليه $won',
          style: _ModeCard.small,
        ),
      ],
      color: const Color(0xFFDD5A24),
      onTap: () => ref.read(soloMeProvider) != null
          ? pushScreen(context, const SoloSetupScreen())
          : pushScreen(context, PlayersScreen(against: () => swapScreen(context, const SoloSetupScreen()))),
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
      art: const ArtImage(GameArt.daily, height: _ModeCard.high),
      title: 'لغز اليوم',
      below: [Text(done ? 'حلّيته!' : 'لغز جديد', style: _ModeCard.small)],
      color: const Color(0xFF0E9087),
      corner: streak > 0
          ? StreakChip(streak)
          : done
          ? Medal.icon(Icons.check_rounded, size: 27, look: SlabLook.right)
          : null,
      onTap: () async {
        await pushScreen(context, const DailyScreen());
        // Back from the puzzle: refresh the streak and the "done" mark.
        ref.invalidate(dailyStoreProvider);
      },
    );
  }
}

/// 🔍 عالم حربوق: a road of puzzles for playing alone, with stars and a rank.
class _HarbouqButton extends ConsumerWidget {
  const _HarbouqButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(harbouqStoreProvider).value?.progress;
    final caseStars = ref.watch(caseStoreProvider).value?.progress.total ?? 0;
    return _ModeCard(
      art: const HarbouqMedal(mood: HarbouqMood.investigate, size: _ModeCard.high),
      title: 'عالم حربوق',
      below: p == null || p.xp == 0
          ? [Text('امسك الملثّم', style: _ModeCard.small)]
          : [Text('رتبة ${p.playerLevel}', style: _ModeCard.small), const TokenRow.star(size: 17), Text('${p.totalStars + caseStars}', style: _ModeCard.small)],
      color: const Color(0xFF7A45D8),
      onTap: () async {
        await pushScreen(context, const HarbouqWorldScreen());
        ref.invalidate(harbouqStoreProvider);
      },
    );
  }
}

/// Something to play alone. Its picture leans out over the card.
class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.art, required this.title, required this.below, required this.color, required this.onTap, this.corner});
  final Widget art;
  final String title;

  /// What is under the title, one after the other.
  final List<Widget> below;
  final Color color;
  final VoidCallback onTap;
  final Widget? corner;

  /// How high the picture is, and how much of that is on the card.
  static const high = 82.0, _on = 47.0;

  static final small = AppText.small.copyWith(fontSize: 14.5, height: 1.3, color: const Color(0xFFFFEFC9));

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    fit: StackFit.passthrough,
    children: [
      PressSlab(
        look: SlabLook.of(color, text: Colors.white),
        radius: 23,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(11, _on, 11, 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // One line each, or the card would keep room for the two they
            // would take if they didn't shrink.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, maxLines: 1, style: AppText.big.copyWith(fontSize: 24, height: 1.25, color: Colors.white)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(spacing: 5, children: below),
            ),
          ],
        ),
      ),
      PositionedDirectional(
        top: _on - high,
        end: 7,
        height: high,
        child: IgnorePointer(child: art),
      ),
      if (corner case final corner?) PositionedDirectional(top: 9, start: 9, child: IgnorePointer(child: corner)),
    ],
  );
}
