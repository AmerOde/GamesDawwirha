import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/times.dart';
import '../../game/game_controller.dart';
import '../../game/titles.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/game_icon.dart';
import '../host/salloum.dart';

/// The 9:16 story card (GAME_DESIGN.md §6). Laid out at 360×640 logical
/// pixels and exported at 3× for a 1080×1920 image.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.game, required this.date});
  final GameState game;
  final DateTime date;

  static const size = Size(360, 640);
  static const maxRanking = 5;
  static const maxTitles = 4;

  @override
  Widget build(BuildContext context) {
    final ranking = game.standings;
    final top = ranking.first;
    final winners = ranking.where((s) => s.score == top.score).toList();
    final nobody = top.score == 0;
    final titles = awardTitles(game, max: maxTitles);
    // Everyone is on the card: one column up to 5, two columns beyond.
    Widget line(Standing s) => _RankLine(
      rank: 1 + ranking.where((o) => o.score > s.score).length,
      emoji: s.emoji,
      avatar: s.avatar,
      name: s.label,
      score: s.score,
      color: s.color,
      gold: !nobody && s.score == top.score,
    );
    final half = (ranking.length / 2).ceil();

    return SizedBox.fromSize(
      size: size,
      child: Material(
        type: MaterialType.transparency,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.nightTop, AppColors.nightMid, AppColors.nightBottom],
              ),
            ),
            child: Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _SkyPainter())),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Column(
                    children: [
                      // Brand + date.
                      Row(
                        children: [
                          Text('دوّرها', style: AppText.logo.copyWith(fontSize: 34, color: AppColors.gold, height: 1.2)),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('سهرة', style: AppText.small.copyWith(fontSize: 12)),
                              Text(cardDate(date), style: AppText.small.copyWith(fontSize: 13, color: AppColors.cream)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // The winner.
                      _WinnerBlock(
                        group: nobody ? const [] : winners,
                        compact: ranking.length > 4,
                        emoji: nobody ? '☕' : winners.map((w) => w.emoji).join(),
                        avatar: nobody || winners.length > 1 ? null : winners.single.avatar,
                        color: nobody ? AppColors.duneFar : top.color,
                        name: nobody ? 'صفر للكل!' : winners.map((w) => w.label).join(' و'),
                        label: nobody
                            ? 'ما أحد فاز… الشاي عليكم'
                            : winners.length > 1
                            ? 'تعادل على القمّة'
                            : 'فايز السهرة • ${top.score} نقطة',
                        score: top.score,
                        crown: !nobody,
                      ),
                      const SizedBox(height: 10),
                      // Ranking.
                      _Panel(
                        child: ranking.length <= maxRanking
                            ? Column(children: [for (final s in ranking) line(s)])
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: Column(children: [for (final s in ranking.take(half)) line(s)])),
                                  Container(width: 1, height: 22.0 * half, margin: const EdgeInsets.symmetric(horizontal: 10), color: Colors.white24),
                                  Expanded(child: Column(children: [for (final s in ranking.skip(half)) line(s)])),
                                ],
                              ),
                      ),
                      const SizedBox(height: 10),
                      // Funny titles.
                      if (titles.isNotEmpty)
                        _Panel(
                          gold: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '🏅 ألقاب السهرة',
                                textAlign: TextAlign.center,
                                style: AppText.big.copyWith(fontSize: 20, color: AppColors.gold),
                              ),
                              const SizedBox(height: 4),
                              for (final t in titles) _TitleLine(title: t),
                            ],
                          ),
                        ),
                      const Spacer(),
                      const SizedBox(height: 6),
                      // Footer with سلّوم.
                      Row(
                        children: [
                          const Salloum(mood: HostMood.celebrating, size: 46),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text('السهرة الجاية أحلى 😉', style: AppText.small.copyWith(fontSize: 12, color: AppColors.cream)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(14)),
                            child: Text(
                              'حمّلها: دوّرها',
                              style: AppText.small.copyWith(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WinnerBlock extends StatelessWidget {
  const _WinnerBlock({
    required this.emoji,
    this.avatar,
    required this.color,
    required this.name,
    required this.label,
    required this.score,
    required this.crown,
    this.group = const [],
    this.compact = false,
  });
  final bool compact;

  /// Everyone sharing first place: on a tie each shows their own face.
  final List<Standing> group;
  final String emoji;
  final String? avatar;
  final Color color;
  final String name;
  final String label;
  final int score;
  final bool crown;

  static const _width = 140.0;

  @override
  Widget build(BuildContext context) {
    final ring = crown ? AppColors.gold : null;
    final big = compact ? 68.0 : 84.0;
    final faces = group.length > 1 && group.any((s) => s.avatar != null) ? group.take(4).toList() : const <Standing>[];
    final size = faces.isEmpty ? big : min(big, _width / faces.length);
    return Column(
      children: [
        Text(label, style: AppText.body.copyWith(fontSize: 15, color: AppColors.sand)),
        SizedBox(
          height: compact ? 92 : 112,
          width: _width,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Soft glow.
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.gold.withValues(alpha: crown ? .45 : 0),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 4 + (big - size) / 2,
                child: faces.isEmpty
                    ? PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: big, ring: ring)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [for (final s in faces) PlayerAvatar(emoji: s.emoji, avatar: s.avatar, color: s.color, size: size, ring: ring)],
                      ),
              ),
              if (crown)
                Positioned(
                  top: 0,
                  child: Transform.rotate(
                    angle: -.18,
                    child: const GameIcon(emoji: '👑', asset: GameArt.crown, size: 34),
                  ),
                ),
            ],
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(name, style: AppText.logo.copyWith(fontSize: 38, color: crown ? AppColors.gold : AppColors.cream, height: 1.25)),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.gold = false});
  final Widget child;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold ? AppColors.gold.withValues(alpha: .7) : Colors.white24, width: 1.5),
      ),
      child: child,
    );
  }
}

class _RankLine extends StatelessWidget {
  const _RankLine({required this.rank, required this.emoji, required this.name, this.avatar, required this.score, required this.color, required this.gold});
  final int rank;
  final String emoji;
  final String? avatar;
  final String name;
  final int score;
  final Color color;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final style = AppText.body.copyWith(fontSize: 15, color: gold ? AppColors.gold : AppColors.cream);
    return SizedBox(
      height: 22,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text('$rank', style: style.copyWith(fontFamily: AppFonts.display, fontSize: 17)),
          ),
          PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: 21),
          const SizedBox(width: 6),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(name, style: style),
            ),
          ),
          Text('$score', style: style.copyWith(fontFamily: AppFonts.display, fontSize: 17)),
        ],
      ),
    );
  }
}

class _TitleLine extends StatelessWidget {
  const _TitleLine({required this.title});
  final AwardedTitle title;

  @override
  Widget build(BuildContext context) {
    final p = title.player;
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.color.withValues(alpha: .25), shape: BoxShape.circle),
            child: Text(title.emoji, style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: title.name,
                          style: AppText.body.copyWith(fontSize: 15, height: 1.3, color: AppColors.gold),
                        ),
                        const TextSpan(text: '  '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 18),
                        ),
                        TextSpan(text: ' ${p.name}', style: AppText.body.copyWith(fontSize: 15, height: 1.3)),
                      ],
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(title.reason, style: AppText.small.copyWith(fontSize: 12, height: 1.2)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fixed stars, a crescent and dunes: the app's night sky, frozen for export.
class _SkyPainter extends CustomPainter {
  const _SkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(7);
    final star = Paint();
    for (var i = 0; i < 55; i++) {
      star.color = Colors.white.withValues(alpha: .25 + rnd.nextDouble() * .6);
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * .8), .6 + rnd.nextDouble() * 1.2, star);
    }
    // Dunes at the bottom.
    final far = Path()
      ..moveTo(0, size.height * .86)
      ..quadraticBezierTo(size.width * .3, size.height * .8, size.width * .6, size.height * .86)
      ..quadraticBezierTo(size.width * .85, size.height * .91, size.width, size.height * .85)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(far, Paint()..color = AppColors.duneFar);
    final near = Path()
      ..moveTo(0, size.height * .93)
      ..quadraticBezierTo(size.width * .45, size.height * .88, size.width, size.height * .95)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(near, Paint()..color = AppColors.dune);
  }

  @override
  bool shouldRepaint(_SkyPainter old) => false;
}
