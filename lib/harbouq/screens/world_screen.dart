import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cases/case_file.dart';
import '../../cases/cases_screen.dart';
import '../../core/nav.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart' show SpeechBubble;
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/night_background.dart';
import '../engine/progress.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../host/harbouq_lines.dart';
import 'levels_screen.dart';
import 'achievements_screen.dart';
import 'play_screen.dart';
import '../daily/harbouq_daily.dart';
import '../engine/achievements.dart';
import '../friends/friends_screen.dart';

/// عالم حربوق: the player's level and XP, حربوق, and the eight games.
class HarbouqWorldScreen extends ConsumerStatefulWidget {
  const HarbouqWorldScreen({super.key});

  @override
  ConsumerState<HarbouqWorldScreen> createState() => _HarbouqWorldScreenState();
}

class _HarbouqWorldScreenState extends ConsumerState<HarbouqWorldScreen> {
  late String _line = switch (ref.read(remoteProvider).event) {
    RemoteEvent(:final emoji, :final xpTimes) when xpTimes > 1 => 'الخبرة ×$xpTimes هالأيام $emoji… لا تفوّتها!',
    _ => HarbouqLines.line(HarbouqEvent.greeting),
  };
  HarbouqMood _mood = HarbouqMood.normal;

  @override
  void initState() {
    super.initState();
    _syncCases();
  }

  /// Cases solved before they counted here still count.
  Future<void> _syncCases() async {
    final cases = await ref.read(caseStoreProvider.future);
    final harbouq = await ref.read(harbouqStoreProvider.future);
    final solved = cases.progress.stars.values.where((s) => s > 0).length;
    final r = await harbouq.syncCases(solved);
    final settled = await settleOpenDaily(harbouq);
    if (settled || r.xp > 0 || r.achievements.isNotEmpty) ref.invalidate(harbouqStoreProvider);
  }

  Future<void> _open(HarbouqGame g) async {
    if (!ref.read(remoteProvider).isOn(g)) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _line = 'هذي اللعبة أعدّلها شوي… راجعة قريب! نجومك محفوظة';
        _mood = HarbouqMood.thinking;
      });
      return;
    }
    if (g == HarbouqGame.mystery) {
      await pushScreen(context, const CasesScreen());
      ref.invalidate(caseStoreProvider);
      return;
    }
    await pushScreen(context, HarbouqLevelsScreen(game: g));
  }

  /// Today's challenge, or, once played, حربوق reminding of tomorrow.
  Future<void> _daily(HarbouqProgress p) async {
    final day = today();
    if (p.dailyDoneOn(day)) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _line = 'خلصت تحدي اليوم: ${p.dailyMarks} (${p.dailyScore} نقطة). ارجع بكرة!';
        _mood = HarbouqMood.cheer;
      });
      return;
    }
    await pushScreen(context, HarbouqPlayScreen.daily(daily: day));
    ref.invalidate(harbouqStoreProvider);
  }

  @override
  Widget build(BuildContext context) {
    final remote = ref.watch(remoteProvider);
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    final caseStars = ref.watch(caseStoreProvider).value?.progress.total ?? 0;
    final last = p.lastGame == null ? null : HarbouqGame.byId(p.lastGame!);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        GameIconButton.back(context),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => pushScreen(context, const HarbouqAchievementsScreen()),
                            child: _PlayerCard(progress: p),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Chip(text: '⭐ ${p.totalStars + caseStars}'),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Harbouq(mood: _mood, size: 150).animate().slideX(begin: .4, curve: Curves.easeOutBack, duration: 600.ms),
                        Expanded(
                          child: Column(
                            children: [
                              ShaderMask(
                                shaderCallback: (r) => const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [AppColors.gold, AppColors.orange],
                                ).createShader(r),
                                child: Text('عالم حربوق', style: AppText.logo.copyWith(fontSize: 46, color: Colors.white)),
                              ).animate().scale(begin: const Offset(.5, .5), curve: Curves.elasticOut, duration: 900.ms),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('ألغاز • تحقيق • ملاحظة • ذكاء', style: AppText.small.copyWith(color: AppColors.cream), maxLines: 1),
                              ),
                              const SizedBox(height: 8),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: SpeechBubble(key: ValueKey(_line), text: _line, tailOnRight: true, maxWidth: 260),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (last != null && remote.isOn(last) && last != HarbouqGame.mystery) ...[
                      const SizedBox(height: 8),
                      BigButton(
                        label: 'تابع: ${last.title}',
                        shine: true,
                        icon: Icons.play_arrow_rounded,
                        color: const Color(0xFF3FBF6B),
                        height: 56,
                        onPressed: () => _open(last),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (remote.isOn(Part.harbouqDaily)) ...[
                          Expanded(
                            child: _Tile(
                              emoji: p.dailyDoneOn(today()) ? '✅' : '☀️',
                              title: 'تحدي اليوم',
                              sub: p.dailyDoneOn(today()) ? (p.dailyStreak > 1 ? '🔥 ${p.dailyStreak} أيام' : 'خلصته اليوم') : 'جديد!',
                              hot: !p.dailyDoneOn(today()),
                              onTap: () => _daily(p),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: _Tile(
                            emoji: '⚔️',
                            title: 'الأصدقاء',
                            sub: p.friends.isEmpty
                                ? 'تحدّاهم'
                                : p.friends.length == 1
                                ? 'صاحب واحد'
                                : p.friends.length == 2
                                ? 'صاحبين'
                                : '${p.friends.length} أصحاب',
                            onTap: () => pushScreen(context, const HarbouqFriendsScreen()),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _Tile(
                            emoji: '🏅',
                            title: 'إنجازاتي',
                            sub: '${p.earned.length} / ${achievements.length}',
                            onTap: () => pushScreen(context, const HarbouqAchievementsScreen()),
                          ),
                        ),
                      ],
                    ).animate(delay: 300.ms).fadeIn().slideY(begin: .2),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: .95,
                  children: [
                    for (final (i, g) in HarbouqGame.values.indexed)
                      _GameCard(
                        game: g,
                        stars: g == HarbouqGame.mystery ? caseStars : p.starsIn(g),
                        on: remote.isOn(g),
                        onTap: () => _open(g),
                      ).animate(delay: (80 * i).ms).fadeIn().scale(begin: const Offset(.85, .85), curve: Curves.easeOutBack),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.progress});
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final f = p.xpForNextLevel == 0 ? 0.0 : p.xpIntoLevel / p.xpForNextLevel;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2E1846).withValues(alpha: .9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Side by side, or one under the other when the card is narrow.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('المستوى ${p.playerLevel} • ${p.title}', style: AppText.button.copyWith(fontSize: 16, color: AppColors.gold)),
              ),
              Text(
                '${p.xpIntoLevel} / ${p.xpForNextLevel} XP',
                textDirection: TextDirection.ltr,
                style: AppText.small.copyWith(fontSize: 12, color: AppColors.cream),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: f.clamp(0, 1),
              minHeight: 9,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation(AppColors.gold),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small square button under حربوق: the daily, friends, achievements.
class _Tile extends StatelessWidget {
  const _Tile({required this.emoji, required this.title, required this.sub, required this.onTap, this.hot = false});
  final String emoji, title, sub;
  final VoidCallback onTap;

  /// Glows to say something new is waiting.
  final bool hot;

  @override
  Widget build(BuildContext context) {
    Widget t = GestureDetector(
      onTap: () {
        Sfx.instance.tap();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A3274), Color(0xFF2E1846)]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hot ? AppColors.orange : AppColors.gold, width: hot ? 3 : 2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .35), offset: const Offset(0, 4)),
            if (hot) BoxShadow(color: AppColors.orange.withValues(alpha: .5), blurRadius: 14),
          ],
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 30)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(title, style: AppText.button.copyWith(fontSize: 16)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(sub, style: AppText.small.copyWith(fontSize: 12, color: hot ? AppColors.orange : AppColors.gold)),
            ),
          ],
        ),
      ),
    );
    if (hot) t = t.animate(onPlay: (c) => c.repeat(reverse: true)).scale(end: const Offset(1.04, 1.04), duration: 900.ms);
    return t;
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2E1846).withValues(alpha: .9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Text(text, style: AppText.button.copyWith(fontSize: 16, color: AppColors.cream)),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.stars, required this.on, required this.onTap});
  final HarbouqGame game;
  final int stars;

  /// Not switched off from afar.
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final px = (200 * MediaQuery.devicePixelRatioOf(context)).round();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.gold, width: 3),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .4), blurRadius: 10, offset: const Offset(0, 5))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The picture sits in its own padded frame and the name plate
              // below it, so neither the art's edges nor its bottom get hidden.
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2C7A), Color(0xFF2A1850)]),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.asset(game.asset, fit: BoxFit.cover, width: double.infinity, cacheWidth: px),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.gold, width: 2),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(game.title, style: AppText.button.copyWith(fontSize: 18, color: AppColors.ink)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!on) Container(color: const Color(0xFF1E1440).withValues(alpha: .55)),
              Positioned(
                top: 12,
                left: 12,
                child: on ? (stars > 0 ? _Badge(text: '⭐ $stars') : const SizedBox()) : const _Badge(text: '🔒 راجعة قريب'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xFF1E1440).withValues(alpha: .85), borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: AppText.small.copyWith(fontSize: 13, color: AppColors.cream)),
    );
  }
}
