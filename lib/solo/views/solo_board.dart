import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../features/host/salloum.dart';
import '../../features/rounds/round_widgets.dart';
import '../../game/plan.dart';
import '../../widgets/art_image.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/big_button.dart';
import '../../widgets/fit.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_bust.dart';
import '../../widgets/round_progress.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../solo_game.dart';
import '../solo_lines.dart';
import '../solo_widgets.dart';

/// After every round: the two on their pillars, which grow by what the round
/// brought. After the last one the stakes are opened here.
class SoloBoardView extends ConsumerStatefulWidget {
  const SoloBoardView({super.key});

  @override
  ConsumerState<SoloBoardView> createState() => _SoloBoardViewState();
}

class _SoloBoardViewState extends ConsumerState<SoloBoardView> with SoloTable {
  late ({int mine, int his}) _from = game.from;

  /// What each put on the round, while it can still be seen.
  late final Map<Side, int> _stakes = game.isLast ? game.stakes : const {};
  bool _open = false;

  bool get _sealed => _stakes.isNotEmpty && !_open;
  Side? get _winner {
    final g = game.gained;
    return g.mine == g.his ? null : (g.mine > g.his ? Side.me : Side.him);
  }

  late final Side? _took = _winner;
  late final ({int mine, int his}) _gained = game.gained;

  @override
  void initState() {
    super.initState();
    _comment();
    Sfx.instance
      ..play(Sound.correct)
      ..light();
    later(1150, () => Sfx.instance.play(Sound.pop));
  }

  void _comment() {
    if (_sealed) return tell('والحين… نفتح الرهان ✉️', HostMood.announcing);
    final lead = game.lead;
    final (lines, look) = switch (lead) {
      0 => (SoloLines.level, HostMood.shocked),
      >= 600 => (SoloLines.farAhead, HostMood.angry),
      > 0 => (SoloLines.youLead, HostMood.sarcastic),
      <= -600 => (SoloLines.farBehind, HostMood.cool),
      _ => (SoloLines.iLead, HostMood.celebrating),
    };
    game.isLast && lead.abs() <= 150 && lead != 0 ? say(SoloLines.close, HostMood.shocked) : say(lines, look);
  }

  void _openStakes() {
    Sfx.instance
      ..play(Sound.paper)
      ..heavy();
    _from = (mine: game.mine, his: game.his);
    setState(() => _open = true);
    // First what was in the envelopes, then what it did.
    later(1300, () {
      solo.payStakes();
      setState(() => game = ref.read(soloProvider)!);
      Sfx.instance
        ..play(_took == Side.me ? Sound.correct : Sound.wrong)
        ..medium();
      _comment();
    });
  }

  /// The envelopes are open, and the pillars have moved.
  bool get _paid => _open && game.stakes.isEmpty;

  @override
  Widget build(BuildContext context) {
    final wheel = Plan.wheelDue(game.index, game.plan.length);
    return NightBackground(
      scene: GameScene.courtyard,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Column(
            children: [
              SizedBox(height: fitted(context, 10, 18)),
              ShowTitle(
                _paid || (_open)
                    ? 'الرهان'
                    : switch (_took) {
                        Side.me => 'الجولة لك!',
                        Side.him => 'الجولة لسلّوم!',
                        null => 'الجولة تعادل',
                      },
                size: 46,
              ).animate(key: ValueKey(_open)).fadeIn(duration: 160.ms).scale(begin: const Offset(1.5, 1.5), curve: Curves.easeOutBack, duration: 340.ms),
              const SizedBox(height: 6),
              RoundProgress(current: game.index, total: game.plan.length, allDone: true),
              Expanded(child: LayoutBuilder(builder: _pillars)),
              const GoldLedge(),
              const SizedBox(height: 12),
              if (!game.isLast) _coming().animate(delay: 900.ms).fadeIn(duration: 250.ms).slideY(begin: .4, curve: Curves.easeOutBack),
              const SizedBox(height: 6),
              HostRow(mood: mood, line: line, size: fitted(context, 88, 104), delay: 500.ms).animate(delay: 450.ms).fadeIn(),
              const SizedBox(height: 10),
              SizedBox(
                height: 66,
                child: _sealed
                    ? BigButton(label: 'افتح الرهان', sign: GameArt.bet, color: AppColors.gold, textColor: AppColors.ink, height: 60, onPressed: _openStakes)
                    : _open && !_paid
                    ? null
                    : game.isLast
                    ? BigButton(
                        label: 'شوف الفايز',
                        sign: GameArt.crown,
                        color: AppColors.gold,
                        textColor: AppColors.ink,
                        height: 60,
                        onPressed: solo.afterBoard,
                      )
                    : wheel
                    ? BigButton(label: 'عجلة الحظ!', sign: GameArt.wheel, color: AppColors.coral, height: 60, onPressed: solo.afterBoard)
                    : BigButton(label: 'الجولة الجاية', icon: Icons.arrow_forward_rounded, height: 60, onPressed: solo.afterBoard),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pillars(BuildContext context, BoxConstraints room) {
    final bust = min(138.0, room.maxHeight * .36), most = room.maxHeight - bust - 34;
    // Of the same measure before and after, so that it is seen who grows.
    final top = [game.mine, game.his, _from.mine, _from.his, SoloNumbers.quizPoints.first].reduce(max);
    // Room for the points and the name, and for what is in the envelope.
    final least = _stakes.isEmpty ? 84.0 : 124.0;
    double high(int score) => least + max(0, most - least) * score / top;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (side, was, now) in [(Side.me, _from.mine, game.mine), (Side.him, _from.his, game.his)])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TweenAnimationBuilder<double>(
                key: ValueKey('$side-$was'),
                tween: Tween(begin: was.toDouble(), end: now.toDouble()),
                duration: const Duration(milliseconds: 1100),
                curve: const Interval(.2, 1, curve: Curves.easeOutCubic),
                builder: (_, score, _) => _Pillar(
                  game: game,
                  side: side,
                  score: score.round(),
                  high: high(score.round()),
                  bust: bust,
                  won: _took == side,
                  gained: _open ? null : (side == Side.me ? _gained.mine : _gained.his),
                  stake: _open ? _stakes[side] : null,
                  stakeWon: _took == null ? null : _took == side,
                  sealed: _sealed,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// The round after this one.
  Widget _coming() {
    final next = game.plan[game.index + 1], last = game.index + 2 == game.plan.length;
    return Slab(
      look: SlabLook.night,
      radius: 19,
      depth: 3,
      rim: last ? AppColors.orange : null,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 14, 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 8,
          children: [
            Text(last ? '🔥 الأخيرة:' : 'الجاية:', style: AppText.button.copyWith(fontSize: 17, color: AppColors.sand)),
            ArtImage(next.art, width: 28, height: 28),
            Text(next.label, style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
          ],
        ),
      ),
    );
  }
}

/// One of the two on what they have.
class _Pillar extends StatelessWidget {
  const _Pillar({
    required this.game,
    required this.side,
    required this.score,
    required this.high,
    required this.bust,
    required this.won,
    required this.gained,
    required this.stake,
    required this.stakeWon,
    required this.sealed,
  });
  final SoloState game;
  final Side side;
  final int score;
  final double high, bust;

  /// Took this round.
  final bool won;
  final int? gained;

  /// What was in the envelope, and whether it came to something: null when
  /// nobody won the round.
  final int? stake;
  final bool? stakeWon;
  final bool sealed;

  @override
  Widget build(BuildContext context) {
    final p = game.playerOf(side), look = side.look;
    final mood = side == Side.him ? (won ? HostMood.celebrating : (game.lead > 0 ? HostMood.sad : game.form.mood)) : null;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            if (won)
              Positioned(
                bottom: -bust * .5,
                child: IgnorePointer(child: SunRays(size: bust * 2.1, rays: 14)),
              ),
            PlayerBust(emoji: p.emoji, avatar: mood?.asset ?? p.avatar, high: bust, flip: side == Side.me),
            if (gained case final gained?)
              PositionedDirectional(
                top: -14,
                end: side == Side.me ? null : 0,
                start: side == Side.me ? 0 : null,
                child: _Chip(
                  '+$gained',
                  gained == 0 ? SlabLook.off : SlabLook.gold,
                ).animate(delay: 250.ms).scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 800.ms),
              ),
          ],
        ),
        SizedBox(
          height: high,
          width: double.infinity,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Positioned.fill(
                child: Slab(
                  look: look,
                  radius: 16,
                  depth: 0,
                  shadow: false,
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(8, 11, 8, sealed || stake != null ? 50 : 3),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$score',
                              style: AppText.logo.copyWith(
                                fontSize: 44,
                                height: 1.15,
                                color: Colors.white,
                                shadows: const [Shadow(color: Color(0x99120430), offset: Offset(0, 3), blurRadius: 3)],
                              ),
                            ),
                            Text(p.name, style: AppText.button.copyWith(fontSize: 19, height: 1.3, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -7,
                right: -7,
                top: -6,
                child: SizedBox(height: 17, child: Slab(look: look, radius: 8, depth: 4)),
              ),
              if (sealed || stake != null) Positioned(bottom: 10, child: _envelope()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _envelope() {
    if (sealed) return Transform.rotate(angle: side == Side.me ? .08 : -.08, child: const _Sealed());
    final n = stake!;
    // No higher than the place it has, however big the letters are.
    return SizedBox(
      height: 37,
      child: FittedBox(
        child: _Chip(
          n == 0
              ? 'ما راهن'
              : switch (stakeWon) {
                  null => '$n بلا فايز',
                  true => '+$n',
                  false => '-$n',
                },
          n == 0 || stakeWon == null ? SlabLook.off : (stakeWon! ? SlabLook.right : SlabLook.wrong),
        ),
      ),
    ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms);
  }
}

class _Sealed extends StatelessWidget {
  const _Sealed();
  @override
  Widget build(BuildContext context) =>
      const ArtImage(envelopeArt, height: 44).restless((a) => a.scaleXY(begin: 1, end: 1.08, duration: 520.ms, curve: Curves.easeInOut));
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.look);
  final String text;
  final SlabLook look;

  @override
  Widget build(BuildContext context) => Slab(
    look: look,
    radius: 15,
    depth: 4,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Text(
      text,
      textDirection: RegExp('[ء-ي]').hasMatch(text) ? null : TextDirection.ltr,
      style: AppText.big.copyWith(fontSize: 23, height: 1.35, color: look.text),
    ),
  );
}
