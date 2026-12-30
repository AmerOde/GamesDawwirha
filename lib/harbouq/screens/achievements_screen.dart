import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/game_icon_button.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/show_card.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';
import '../../widgets/woven_title.dart';
import '../engine/achievements.dart';
import '../engine/progress.dart';
import '../engine/ranks.dart';
import '../host/harbouq.dart';
import '../widgets/gift_picture.dart';
import '../widgets/rank_plate.dart';
import '../widgets/thing.dart';

/// The player's title, what the ranks bring, numbers and achievements.
class HarbouqAchievementsScreen extends ConsumerWidget {
  const HarbouqAchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(harbouqStoreProvider).value?.progress ?? const HarbouqProgress();
    // Unlocked first, then the closest to unlocking.
    final ordered = [...achievements]
      ..sort((a, b) {
        final ea = p.earned.contains(a.id), eb = p.earned.contains(b.id);
        if (ea != eb) return ea ? -1 : 1;
        return b.progress(p).compareTo(a.progress(p));
      });
    // It scrolls on behind the bars of the phone.
    final bars = MediaQuery.paddingOf(context);
    return Scaffold(
      body: NightBackground(
        scene: GameScene.harbouq,
        veil: SceneVeil.strong,
        child: ListView(
          padding: EdgeInsets.fromLTRB(14, bars.top + 8, 14, bars.bottom + 24),
          children: [
            Row(
              children: [
                GameIconButton.back(context),
                const SizedBox(width: 8),
                const Expanded(child: Center(child: ShowTitle('رتبتي', size: 40))),
                const SizedBox(width: 6),
                CountPlate('${p.lenses}', sign: const ArtImage(GameArt.magnifier, height: 27)),
              ],
            ),
            const SizedBox(height: 14),
            _RankCard(progress: p).animate().fadeIn(duration: 200.ms).slideY(begin: .15, curve: Curves.easeOutBack),
            const SizedBox(height: 16),
            const WovenTitle('هدايا الرتب'),
            const SizedBox(height: 10),
            _Gifts(key: ValueKey(p.playerLevel), level: p.playerLevel).animate(delay: 120.ms).fadeIn(),
            const SizedBox(height: 24),
            _Stats(progress: p).animate(delay: 180.ms).fadeIn(),
            const SizedBox(height: 16),
            WovenTitle('الإنجازات ${p.achieved}/${achievements.length}'),
            const SizedBox(height: 10),
            for (final (i, a) in ordered.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _AchievementTile(achievement: a, progress: p),
              ).animate(delay: (40 * min(i, 6)).ms).fadeIn(duration: 200.ms).slideX(begin: .1, curve: Curves.easeOutCubic),
          ],
        ),
      ),
    );
  }
}

/// The title of the player on a card, between the medal of the level and حربوق.
class _RankCard extends StatelessWidget {
  const _RankCard({required this.progress});
  final HarbouqProgress progress;

  static const _medal = 88.0, _host = 112.0;

  @override
  Widget build(BuildContext context) {
    final p = progress, next = nextTitle(p.playerLevel);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ShowCard(
          color: const Color(0xFF7A45D8),
          fit: CardFit.hug,
          high: 66,
          padding: const EdgeInsets.fromLTRB(10, 11, 10, 6),
          band: Padding(
            padding: const EdgeInsetsDirectional.only(start: _medal + 6, end: _host - 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text('لقبك', style: AppText.small.copyWith(fontSize: 14, height: 1.1, color: const Color(0xFFFFEFC9))),
                  ShowTitle.cream(p.title, size: 29),
                ],
              ),
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(start: _medal - 4, end: _host - 18),
                child: Column(
                  spacing: 2,
                  children: [
                    FillBar(p.xpForNextLevel == 0 ? 0 : p.xpIntoLevel / p.xpForNextLevel, color: AppColors.gold, high: 16),
                    Text(
                      '${p.xpIntoLevel}/${p.xpForNextLevel} XP',
                      textDirection: TextDirection.ltr,
                      style: AppText.small.copyWith(fontSize: 13.5, color: const Color(0xFF8A5520)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              Text(
                next == null ? 'وصلت أعلى لقب!' : 'اللقب الجاي: ${next.title} (المستوى ${next.level})',
                style: AppText.button.copyWith(fontSize: 15.5, color: AppColors.ink),
              ),
            ],
          ),
        ),
        PositionedDirectional(
          start: 12,
          top: 18,
          child: Medal.text('${p.playerLevel}', size: _medal, core: RankPlate.core),
        ),
        const PositionedDirectional(
          end: 6,
          top: -14,
          child: HarbouqMedal(mood: HarbouqMood.cheer, size: _host),
        ),
      ],
    );
  }
}

/// What every level brings, one after the other: those the player has, the
/// next one, and what there is still to come.
class _Gifts extends StatefulWidget {
  const _Gifts({super.key, required this.level});
  final int level;

  @override
  State<_Gifts> createState() => _GiftsState();
}

class _GiftsState extends State<_Gifts> {
  static const _wide = 112.0, _gap = 8.0;

  /// The next one, and one of those before it.
  late final _scroll = ScrollController(initialScrollOffset: max(0, widget.level - 2) * (_wide + _gap));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 166,
    child: ListView.separated(
      controller: _scroll,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      itemCount: max(lastGift, widget.level + 1) - 1,
      separatorBuilder: (_, _) => const SizedBox(width: _gap),
      itemBuilder: (_, i) => SizedBox(
        width: _wide,
        child: _GiftTile(giftOf(i + 2)!, level: widget.level),
      ),
    ),
  );
}

class _GiftTile extends StatelessWidget {
  const _GiftTile(this.gift, {required this.level});
  final Gift gift;

  /// The player's.
  final int level;

  @override
  Widget build(BuildContext context) {
    final got = level >= gift.level, next = level + 1 == gift.level;
    return Slab(
      look: got ? SlabLook.violet : SlabLook.night,
      rim: got || next ? AppColors.gold : null,
      radius: 19,
      padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Medal.text('${gift.level}', size: 28, core: got ? RankPlate.core : SlabLook.off),
              if (got)
                Medal.icon(Icons.check_rounded, size: 24, look: SlabLook.right)
              else if (next)
                Text('الجاية', style: AppText.big.copyWith(fontSize: 14.5, height: 1.2, color: AppColors.gold))
              else
                const Icon(Icons.lock_rounded, size: 20, color: Color(0xFF8E80B4)),
            ],
          ),
          Opacity(opacity: got || next ? 1 : .55, child: GiftPicture(gift, size: 54)),
          const SizedBox(height: 3),
          Expanded(
            child: Center(
              child: Text(
                gift.perk == null ? gift.title : gift.perk!.says,
                textAlign: TextAlign.center,
                style: AppText.small.copyWith(
                  fontSize: gift.perk == null ? 14.5 : 12.5,
                  height: 1.25,
                  color: got || next ? AppColors.cream : const Color(0xFFC3B6E0),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.progress});
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final answered = p.stat(Stat.correct) + p.stat(Stat.wrong);
    final accuracy = answered == 0 ? '—' : '${(100 * p.stat(Stat.correct) / answered).round()}%';
    Widget art(String file) => ArtImage(file, height: _Stat.high);
    final tiles = [
      _Stat(Medal.icon(Icons.check_rounded, size: 34, look: SlabLook.right), 'أجوبة صح', '${p.stat(Stat.correct)}'),
      _Stat(art(GameArt.magnifier), 'الدقة', accuracy),
      _Stat(const Thing('🔥', size: _Stat.high), 'أطول سلسلة', '${p.stat(Stat.bestStreak)}'),
      _Stat(art(GameArt.lightning), 'أجوبة سريعة', '${p.stat(Stat.fast)}'),
      _Stat(const TokenRow.star(size: 38), 'محطات كاملة', '${p.perfectLevels}'),
      _Stat(art(GameArt.mystery), 'قضايا محلولة', '${p.stat(Stat.cases)}'),
      _Stat(art(GameArt.daily), 'تحدي اليوم', '${p.stat(Stat.dailies)}'),
      _Stat(art(GameArt.duel), 'تحديات', '${p.stat(Stat.duels)}'),
    ];
    return Column(
      spacing: 20,
      children: [
        for (var r = 0; r < tiles.length; r += 4) Row(spacing: 7, children: [for (final tile in tiles.skip(r).take(4)) Expanded(child: tile)]),
      ],
    );
  }
}

/// A number of the player's, under its picture.
class _Stat extends StatelessWidget {
  const _Stat(this.sign, this.label, this.value);
  final Widget sign;
  final String label, value;

  static const high = 42.0;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Slab(
        look: SlabLook.violet,
        radius: 17,
        padding: const EdgeInsets.fromLTRB(5, high * .62, 5, 3),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: AppText.big.copyWith(fontSize: 25, height: 1.25, color: AppColors.gold)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: AppText.small.copyWith(fontSize: 13.5, height: 1.2, color: AppColors.cream)),
              ),
            ],
          ),
        ),
      ),
      Positioned(
        top: -high * .38,
        height: high,
        child: Center(child: sign),
      ),
    ],
  );
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({required this.achievement, required this.progress});
  final Achievement achievement;
  final HarbouqProgress progress;

  @override
  Widget build(BuildContext context) {
    final a = achievement, done = progress.earned.contains(a.id);
    final sign = Thing(a.emoji, size: 34);
    return Slab(
      look: done ? SlabLook.violet : SlabLook.night,
      rim: done ? AppColors.gold : null,
      radius: 20,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 7, 11, 7),
      child: Row(
        spacing: 11,
        children: [
          Medal(
            size: 64,
            look: done ? SlabLook.gold : SlabLook.off,
            core: done ? SlabLook.paper : SlabLook.night,
            child: done ? sign : Opacity(opacity: .4, child: sign),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: AppText.big.copyWith(fontSize: 21, height: 1.25, color: done ? AppColors.gold : AppColors.cream)),
                Text(a.goalText, style: AppText.small.copyWith(fontSize: 14, height: 1.3, color: done ? AppColors.cream : const Color(0xFFC3B6E0))),
                if (!done && a.goal > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Row(
                      spacing: 8,
                      children: [
                        Expanded(child: FillBar(a.progress(progress), color: SlabLook.right.face, high: 12)),
                        Text(
                          '${a.value(progress).clamp(0, a.goal)}/${a.goal}',
                          textDirection: TextDirection.ltr,
                          style: AppText.small.copyWith(fontSize: 13, color: AppColors.cream),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              if (done) Medal.icon(Icons.check_rounded, size: 30, look: SlabLook.right),
              if (a.xp > 0)
                Text(
                  '\u2066+${a.xp} XP\u2069',
                  style: AppText.big.copyWith(fontSize: 14.5, height: 1.2, color: done ? AppColors.gold : const Color(0xFFC3B6E0)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
