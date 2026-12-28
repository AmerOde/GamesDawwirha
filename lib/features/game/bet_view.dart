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
import '../../widgets/night_background.dart';
import '../../widgets/player_avatar.dart';
import '../../widgets/show_title.dart';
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
              for (final (i, r) in rules.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.star_rounded, color: AppColors.turquoise, size: 22),
                      const SizedBox(width: 6),
                      Expanded(child: Text(r, style: AppText.body.copyWith(fontSize: 18))),
                    ],
                  ),
                ).animate(delay: (400 + 120 * i).ms).fadeIn().slideX(begin: .2),
            ],
          ),
        ),
        HostRow(mood: HostMood.wink, line: _line),
        const SizedBox(height: 12),
        BigButton(label: 'يلا نراهن', color: AppColors.gold, textColor: AppColors.ink, onPressed: () => setState(() => _stage = _Stage.handOff)),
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
          child: Text.rich(
            TextSpan(
              children: [
                faceIn(_p, size: 36),
                TextSpan(text: ' ${_p.name}'),
              ],
            ),
            style: AppText.big.copyWith(color: _p.color),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('مين بيكسب الجولة الأخيرة؟', style: AppText.title.copyWith(fontSize: 30)),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: g.isTeams
              ? Row(
                  children: [
                    for (final t in Team.values) ...[if (t != Team.values.first) const SizedBox(width: 12), Expanded(child: _teamCard(t))],
                  ],
                )
              : PlayerGrid(
                  players: g.roster,
                  itemBuilder: (p, avatar) => PlayerPick(
                    player: p,
                    size: avatar * .8,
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: AppColors.turquoise.withValues(alpha: .2), borderRadius: BorderRadius.circular(18)),
            child: Text('🎁 رهان مجاني بـ${PartyNumbers.freeBet}: تكسب وما تخسر', style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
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
                ChoiceChip(
                  label: Text(
                    a == 0 ? 'ولا شي' : (a == score ? 'كلّه $a 🔥' : '$a'),
                    style: AppText.button.copyWith(fontSize: 19, color: _amount == a ? AppColors.ink : AppColors.cream),
                  ),
                  selected: _amount == a,
                  showCheckmark: false,
                  selectedColor: AppColors.gold,
                  backgroundColor: Colors.white.withValues(alpha: .08),
                  side: BorderSide(color: _amount == a ? AppColors.gold : Colors.white24, width: 2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  onSelected: (_) {
                    Sfx.instance
                      ..play(Sound.pop)
                      ..tap();
                    setState(() => _amount = a);
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        BigButton(label: 'راهنت 🤫', color: AppColors.gold, textColor: AppColors.ink, onPressed: ready ? _confirm : null),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _teamCard(Team t) {
    final on = _pickTeam == t;
    return GestureDetector(
      onTap: () {
        Sfx.instance
          ..play(Sound.pop)
          ..tap();
        setState(() => _pickTeam = t);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: on ? t.color.withValues(alpha: .35) : Colors.white.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: on ? t.color : Colors.white24, width: on ? 4 : 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(t.emoji, style: const TextStyle(fontSize: 64)),
            FittedBox(
              child: Text(t.label, style: AppText.big.copyWith(color: t.color)),
            ),
          ],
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
              BigButton(label: 'شوف الفايز 👑', color: AppColors.gold, textColor: AppColors.ink, onPressed: () => ref.read(gameProvider.notifier).settleBets()),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Text(
        text,
        style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _row(Player p, Bet b, int delta) {
    final pick = b.player == null ? null : g.playerById(b.player!);
    final (chip, color) = switch (delta) {
      > 0 => ('✅ +$delta', AppColors.turquoise),
      < 0 => ('❌ $delta', AppColors.coral),
      _ => ('➖ 0', Colors.white38),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Color.alphaBlend(Colors.white.withValues(alpha: .08), AppColors.nightMid),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        children: [
          PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 42),
          const SizedBox(width: 10),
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
            style: AppText.big.copyWith(fontSize: 22, color: color),
          ),
        ],
      ),
    );
  }
}
