import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/numbers.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../widgets/big_button.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/background_theme.dart';
import '../../widgets/fit.dart';
import '../../widgets/medal.dart';
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/rule_row.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../host/host_lines.dart';
import '../host/salloum.dart';
import '../rounds/round_widgets.dart';

enum _Stage { intro, handOff, choose }

/// 💰 Before the last round, the phone goes around and everyone secretly
/// bets on who will win it.
class BetView extends ConsumerStatefulWidget {
  const BetView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<BetView> createState() => _BetViewState();
}

class _BetViewState extends ConsumerState<BetView> {
  _Stage _stage = _Stage.intro;
  int _i = 0;
  final _bets = <int, Bet>{};
  int? _pickPlayer;
  Team? _pickTeam;
  int? _amount;
  late final String _line = HostLines.pick(HostLines.betIntro);

  GameState get g => widget.game;
  Player get _p => g.roster[_i];
  bool get _free => g.scoreOf(_p) <= 0;
  bool get _picked => _pickPlayer != null || _pickTeam != null;

  void _confirm() {
    final amount = _free ? PartyNumbers.freeBet : _amount!;
    _bets[_p.id] = Bet(amount: amount, player: _pickPlayer, team: _pickTeam, free: _free);
    Sfx.instance
      ..play(Sound.whoosh)
      ..medium();
    if (_i == g.roster.length - 1) {
      ref.read(gameProvider.notifier).placeBets(Map.of(_bets));
      return;
    }
    setState(() {
      _i++;
      _stage = _Stage.handOff;
      _pickPlayer = null;
      _pickTeam = null;
      _amount = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.camp,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: switch (_stage) {
              _Stage.intro => _intro(),
              _Stage.handOff => HandOffPanel(
                key: ValueKey('hand-$_i'),
                player: _p,
                hint: 'رهانك سرّي… لا أحد يطالع 🤫',
                onReady: () => setState(() => _stage = _Stage.choose),
              ),
              _Stage.choose => _choose(),
            },
          ),
        ),
      ),
    );
  }

  Widget _intro() {
    const rules = [
      'كل واحد يراهن سرّاً: مين بيجيب أكثر نقاط بالجولة الأخيرة؟',
      'تقدر تراهن على نفسك أو على غيرك',
      'رهانك صح؟ تكسب قدّه • غلط؟ يروح عليك',
      '🎁 اللي ما عنده نقاط ياخذ رهان مجاني بـ${PartyNumbers.freeBet}',
    ];
    return Column(
      children: [
        Expanded(
          child: Middle(
            children: [
              const GameIcon(emoji: '💰', asset: GameArt.bet, size: 96).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms),
              const ShowTitle('وقت الرهان!', size: 58).animate(delay: 200.ms).fadeIn(),
              const SizedBox(height: 14),
              RuleList(
                children: [
                  for (final (i, r) in rules.indexed) RuleRow(r, number: i + 1, size: 18).animate(delay: (400 + 120 * i).ms).fadeIn().slideX(begin: .2),
                ],
              ),
            ],
          ),
        ),
        HostRow(mood: HostMood.wink, line: _line),
        const SizedBox(height: 12),
        BigButton(
          label: 'يلا نراهن',
          sign: GameArt.bet,
          color: AppColors.gold,
          textColor: AppColors.ink,
          onPressed: () => setState(() => _stage = _Stage.handOff),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _choose() {
    final score = g.scoreOf(_p);
    final choices = GameController.betChoices(score);
    final ready = _picked && (_free || _amount != null);
    return Column(
      children: [
        const SizedBox(height: 14),
        // One line each: the room is for the faces.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: PlayerChip(_p, score: score),
        ),
        const SizedBox(height: 6),
        const ShowTitle('مين بيكسب الجولة الأخيرة؟', size: 29),
        const SizedBox(height: 10),
        Expanded(
          child: g.isTeams
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 330),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [for (final t in Team.values) Expanded(child: _teamCard(t))],
                    ),
                  ),
                )
              : PlayerGrid(
                  players: g.roster,
                  itemBuilder: (p, avatar) => PlayerPick(
                    player: p,
                    size: avatar,
                    selected: _pickPlayer == p.id,
                    dim: _pickPlayer != null && _pickPlayer != p.id,
                    onTap: () {
                      Sfx.instance
                        ..play(Sound.pop)
                        ..tap();
                      setState(() => _pickPlayer = p.id);
                    },
                  ),
                ),
        ),
        const SizedBox(height: 12),
        if (_free)
          Slab(
            look: SlabLook.right,
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text('🎁 رهان مجاني بـ${PartyNumbers.freeBet}: تكسب وما تخسر', style: AppText.button.copyWith(fontSize: 19, color: Colors.white)),
          )
        else ...[
          Text('كم تراهن؟ (عندك $score)', style: AppText.body.copyWith(color: AppColors.sand)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final a in choices)
                PressSlab(
                  key: ValueKey('stake-$a'),
                  look: _amount == a ? SlabLook.gold : SlabLook.violet,
                  radius: 18,
                  depth: 5,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  onTap: () => setState(() => _amount = a),
                  child: Text(
                    a == 0 ? 'ولا شي' : (a == score ? 'كلّه $a 🔥' : '$a'),
                    style: AppText.button.copyWith(fontSize: 19, color: _amount == a ? AppColors.ink : AppColors.cream),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        BigButton(label: 'راهنت', icon: Icons.lock_rounded, color: AppColors.gold, textColor: AppColors.ink, onPressed: ready ? _confirm : null),
        const SizedBox(height: 18),
      ],
    );
  }

  /// A team, and who is in it.
  Widget _teamCard(Team t) {
    final on = _pickTeam == t, passed = !on && _pickTeam != null;
    return PressSlab(
      onTap: () => setState(() => _pickTeam = t),
      radius: 26,
      depth: 8,
      look: on
          ? SlabLook.of(t.color)
          : passed
          ? SlabLook.off
          : SlabLook.lerp(SlabLook.violet, SlabLook.of(t.color, text: AppColors.cream), .22),
      rim: on ? AppColors.gold : null,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Opacity(
        opacity: passed ? .4 : 1,
        child: Center(
          child: ShrinkToFit(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 9,
              children: [
                Medal(
                  size: 96,
                  core: SlabLook.of(t.color),
                  child: Text(t.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 46, height: 1.2)),
                ),
                ShowTitle.cream(t.label, size: 28),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in g.roster)
                      if (g.teamOf(p) == t) PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 42),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 💰 After the last round: who won it, and how every secret bet went.
class BetRevealView extends ConsumerStatefulWidget {
  const BetRevealView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<BetRevealView> createState() => _BetRevealViewState();
}

class _BetRevealViewState extends ConsumerState<BetRevealView> {
  late final _outcome = GameController.betOutcome(widget.game);
  late final _winners = GameController.lastRoundWinners(widget.game);
  late final _line = HostLines.pick(HostLines.betReveal);
  final _timers = <Timer>[];

  GameState get g => widget.game;
  bool get _none => _winners.players.isEmpty && _winners.teams.isEmpty;

  @override
  void initState() {
    super.initState();
    Sfx.instance.play(Sound.drumroll);
    // One sound per bet, in time with its row appearing.
    for (final (i, id) in g.bets.keys.indexed) {
      _timers.add(
        Timer(Duration(milliseconds: 1400 + 450 * i), () {
          final d = _outcome[id] ?? 0;
          Sfx.instance
            ..play(d > 0 ? Sound.correct : (d < 0 ? Sound.wrong : Sound.pop))
            ..light();
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    Sfx.instance.stop(Sound.drumroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gains = GameController.lastRoundGains(g);
    return NightBackground(
      scene: GameScene.camp,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 16),
              const ScreenTitle('الرهانات', art: GameArt.bet, size: 44).animate().fadeIn().slideY(begin: -.4),
              const SizedBox(height: 8),
              _winnerBanner(gains).animate(delay: 500.ms).fadeIn().scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    for (final (i, e) in g.bets.entries.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _row(g.playerById(e.key), e.value, _outcome[e.key] ?? 0),
                      ).animate(delay: (1400 + 450 * i).ms).fadeIn().slideX(begin: -.3, curve: Curves.easeOutBack),
                  ],
                ),
              ),
              HostRow(mood: _none ? HostMood.sad : HostMood.happy, line: _none ? HostLines.betNone : _line, size: 86),
              const SizedBox(height: 12),
              BigButton(
                label: 'شوف الفايز',
                sign: GameArt.crown,
                color: AppColors.gold,
                textColor: AppColors.ink,
                onPressed: () => ref.read(gameProvider.notifier).settleBets(),
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _winnerBanner(Map<int, int> gains) {
    final String text;
    if (_none) {
      text = 'ولا أحد جاب نقاط بالجولة الأخيرة';
    } else if (g.isTeams) {
      text = '⭐ ${_winners.teams.map((t) => '${t.emoji} ${t.label}').join(' و')} كسب الجولة الأخيرة';
    } else {
      final names = _winners.players.map((id) => g.playerById(id).name).join(' و');
      text = '⭐ $names كسب الجولة الأخيرة (+${gains[_winners.players.first]})';
    }
    return SizedBox(
      width: double.infinity,
      child: Slab(
        look: _none ? SlabLook.night : SlabLook.gold,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Text(
          text,
          style: AppText.button.copyWith(fontSize: 19, color: _none ? AppColors.cream : AppColors.ink),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _row(Player p, Bet b, int delta) {
    final pick = b.player == null ? null : g.playerById(b.player!);
    final (chip, color, look, sign) = switch (delta) {
      > 0 => ('+$delta', AppColors.turquoise, SlabLook.right, Icons.check_rounded),
      < 0 => ('$delta', AppColors.coral, SlabLook.wrong, Icons.close_rounded),
      _ => ('0', null, SlabLook.off, Icons.remove_rounded),
    };
    return Slab(
      look: SlabLook.night,
      radius: 22,
      rim: color,
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
      child: Row(
        spacing: 6,
        children: [
          PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 44),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // All of both lines, the amount at the end above all.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(p.name, style: AppText.body.copyWith(fontSize: 18)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      children: b.amount == 0
                          ? const [TextSpan(text: 'ما راهن 🐔')]
                          : [
                              const TextSpan(text: 'راهن على '),
                              if (pick != null) faceIn(pick, size: 20) else TextSpan(text: b.team?.emoji),
                              TextSpan(text: ' ${pick?.name ?? b.team?.label ?? ''} بـ${b.amount}${b.free ? ' 🎁' : ''}'),
                            ],
                    ),
                    style: AppText.small,
                  ),
                ),
              ],
            ),
          ),
          Text(
            chip,
            textDirection: TextDirection.ltr,
            style: AppText.big.copyWith(fontSize: 24, color: color ?? AppColors.sand),
          ),
          Medal.icon(sign, size: 30, look: look),
        ],
      ),
    );
  }
}
