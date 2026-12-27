import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/background_theme.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/player_avatar.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'duel_lines.dart';

enum _Stage { intro, countdown, fight, result }

/// ⚔️ الثأر: the two closest players face off over one question, the phone
/// flat between them. Each has their own half of the screen; the first right
/// answer takes [PartyNumbers.duelPoints] from the other, and a
/// wrong one locks that half.
class DuelView extends ConsumerStatefulWidget {
  const DuelView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<DuelView> createState() => _DuelViewState();
}

class _DuelViewState extends ConsumerState<DuelView> with PausableState {
  _Stage _stage = _Stage.intro;
  late final (Player, Player) _pair = widget.game.duel!;
  late final TriviaQuestion _q = TriviaQuestion.of(widget.game.trivia!);
  final _locked = <int>{};
  final _picked = <int, int>{};
  Player? _winner;
  bool _over = false;
  int _left = PartyNumbers.duelSeconds;
  Timer? _clock;
  Timer? _toResult;
  late String _line = HostLines.pick(DuelLines.intro);

  @override
  void dispose() {
    _clock?.cancel();
    _toResult?.cancel();
    super.dispose();
  }

  void _fight() {
    setState(() => _stage = _Stage.fight);
    release();
  }

  @override
  void release() => _clock = Timer.periodic(const Duration(seconds: 1), (t) {
    if (_over) return t.cancel();
    setState(() => _left--);
    if (_left <= 5 && _left > 0) Sfx.instance.play(Sound.tickUrgent);
    if (_left <= 0) {
      Sfx.instance.play(Sound.timeup);
      _end(null);
    }
  });

  @override
  bool get running => _clock?.isActive ?? false;
  @override
  void hold() => _clock?.cancel();

  void _answer(Player p, int option) {
    if (_over || _locked.contains(p.id)) return;
    setState(() => _picked[p.id] = option);
    if (option == _q.answer) {
      Sfx.instance
        ..play(Sound.correct)
        ..heavy();
      _end(p);
    } else {
      Sfx.instance
        ..play(Sound.wrong)
        ..medium();
      setState(() => _locked.add(p.id));
      if (_locked.length == 2) _end(null);
    }
  }

  void _end(Player? winner) {
    if (_over) return;
    _clock?.cancel();
    ref.read(gameProvider.notifier).recordDuel(winner);
    setState(() {
      _over = true;
      _winner = winner;
      _line = winner == null ? HostLines.pick(DuelLines.none) : HostLines.pick(DuelLines.win, winner.name);
    });
    // Let both see the right answer before the result.
    _toResult = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _stage = _Stage.result);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: GameScene.camp,
        glow: _winner?.color,
        child: SafeArea(
          child: switch (_stage) {
            _Stage.intro => _intro(),
            _Stage.countdown => CountdownSplash(caption: '⚔️ استعدّوا', onDone: _fight),
            _Stage.fight => _arena(),
            _Stage.result => _result(),
          },
        ),
      ),
    );
  }

  Widget _intro() {
    final g = widget.game;
    Widget side(Player p) => Expanded(
      child: Column(
        children: [
          PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 96, glow: true),
          const SizedBox(height: 6),
          FittedBox(
            child: Text(p.name, style: AppText.logo.copyWith(fontSize: 34, color: p.color)),
          ),
          Text('${g.scoreOf(p)}', style: AppText.big.copyWith(fontSize: 22, color: AppColors.sand)),
        ],
      ),
    );
    const rules = ['حطّوا الجوال بينكم، كل واحد من جهته', 'سؤال واحد، وأول جواب صح ياخذ ${PartyNumbers.duelPoints} من الثاني', 'جواب غلط؟ تنقفل جهتك 🔒'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        children: [
          const SizedBox(height: 20),
          const GameIcon(emoji: '⚔️', asset: GameArt.duel, size: 64).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms),
          Text(
            'الثأر!',
            style: AppText.logo.copyWith(fontSize: 64, color: AppColors.coral),
          ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 1000.ms).then().shake(hz: 4, rotation: .05, duration: 500.ms),
          Expanded(
            child: Middle(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    side(_pair.$1).animate().slideX(begin: .8, curve: Curves.easeOutBack, duration: 600.ms),
                    Text(
                      'VS',
                      style: AppText.logo.copyWith(fontSize: 44, color: AppColors.gold),
                    ).animate(delay: 500.ms).scale(begin: const Offset(3, 3), curve: Curves.easeOutBack),
                    side(_pair.$2).animate().slideX(begin: -.8, curve: Curves.easeOutBack, duration: 600.ms),
                  ],
                ),
                const SizedBox(height: 20),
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
                  ).animate(delay: (700 + 120 * i).ms).fadeIn().slideX(begin: .2),
              ],
            ),
          ),
          HostRow(mood: HostMood.angry, line: _line),
          const SizedBox(height: 12),
          BigButton(
            label: 'جاهزين ⚔️',
            color: AppColors.coral,
            onPressed: () {
              Sfx.instance.play(Sound.whoosh);
              setState(() => _stage = _Stage.countdown);
            },
          ),
          const SizedBox(height: 18),
        ],
      ),
    );
  }

  /// Two halves facing each other: the top one upside down for the player
  /// sitting across.
  Widget _arena() {
    return Column(
      children: [
        Expanded(child: RotatedBox(quarterTurns: 2, child: _half(_pair.$1))),
        Container(
          height: 54,
          alignment: Alignment.center,
          child: Text(
            _over ? (_winner == null ? '🤝' : '⚔️') : '$_left',
            style: AppText.logo.copyWith(fontSize: 38, color: _left <= 5 ? AppColors.coral : AppColors.gold, height: 1.2),
          ),
        ),
        Expanded(child: _half(_pair.$2)),
      ],
    );
  }

  Widget _half(Player p) {
    final locked = _locked.contains(p.id);
    final won = _winner == p;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: won ? AppColors.gold.withValues(alpha: .22) : Colors.white.withValues(alpha: locked ? .02 : .07),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: won ? AppColors.gold : (locked ? AppColors.coral : p.color), width: 3),
      ),
      child: Column(
        children: [
          Row(
            children: [
              PlayerAvatar(emoji: p.emoji, avatar: p.avatar, color: p.color, size: 34),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(p.name, style: AppText.button.copyWith(fontSize: 20, color: p.color)),
                ),
              ),
              if (locked) const Text('🔒', style: TextStyle(fontSize: 24)),
              if (won) const Text('👑', style: TextStyle(fontSize: 26)),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            flex: 2,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Text(_q.text, style: AppText.big.copyWith(fontSize: 22, height: 1.4), textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            flex: 3,
            child: Column(
              children: [
                for (var r = 0; r < 2; r++) ...[
                  if (r > 0) const SizedBox(height: 8),
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < 2; c++) ...[if (c > 0) const SizedBox(width: 8), Expanded(child: _option(p, r * 2 + c, locked))],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(Player p, int i, bool locked) {
    if (i >= _q.options.length) return const SizedBox.shrink();
    final picked = _picked[p.id] == i;
    final right = i == _q.answer;
    final Color bg;
    if (_over && right) {
      bg = AppColors.turquoise;
    } else if (picked && !right) {
      bg = AppColors.coral;
    } else {
      bg = Colors.white.withValues(alpha: locked || _over ? .06 : .14);
    }
    return GestureDetector(
      onTap: () => _answer(p, i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: AnswerText(_q.options[i], style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
      ),
    );
  }

  Widget _result() {
    final loser = _winner == null ? null : (_winner == _pair.$1 ? _pair.$2 : _pair.$1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        children: [
          const Spacer(),
          if (_winner != null) ...[
            PlayerAvatar(
              emoji: _winner!.emoji,
              avatar: _winner!.avatar,
              color: _winner!.color,
              size: 130,
              glow: true,
              ring: AppColors.gold,
            ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_winner!.name, style: AppText.logo.copyWith(fontSize: 44, color: _winner!.color)),
                  const SizedBox(width: 12),
                  Text(
                    '+${PartyNumbers.duelPoints}',
                    textDirection: TextDirection.ltr,
                    style: AppText.logo.copyWith(fontSize: 44, color: AppColors.gold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PlayerAvatar(emoji: loser!.emoji, avatar: loser.avatar, color: loser.color, size: 40),
                  const SizedBox(width: 8),
                  Text(loser.name, style: AppText.big.copyWith(fontSize: 24, color: AppColors.sand)),
                  const SizedBox(width: 8),
                  Text(
                    '-${PartyNumbers.duelPoints}',
                    textDirection: TextDirection.ltr,
                    style: AppText.big.copyWith(fontSize: 24, color: AppColors.coral),
                  ),
                ],
              ),
            ).animate(delay: 500.ms).fadeIn().slideY(begin: .4),
          ] else
            const Text('🤝', style: TextStyle(fontSize: 110)).animate().shake(),
          const SizedBox(height: 14),
          Text('الجواب: ${_q.options[_q.answer]}', style: AppText.body.copyWith(color: AppColors.turquoise)),
          const Spacer(),
          HostRow(mood: _winner == null ? HostMood.sad : HostMood.celebrating, line: _line),
          const SizedBox(height: 12),
          BigButton(label: 'الجولة الجاية', icon: Icons.arrow_forward_rounded, onPressed: () => ref.read(gameProvider.notifier).nextRound()),
          const SizedBox(height: 18),
        ],
      ),
    );
  }
}

/// A trivia item with its options shuffled once, so both duel halves show
/// the same order.
class TriviaQuestion {
  TriviaQuestion._(this.text, this.options, this.answer);

  factory TriviaQuestion.of(TriviaItem t) {
    final options = [t.answer, ...t.wrong.take(3)]..shuffle();
    return TriviaQuestion._(t.text, options, options.indexOf(t.answer));
  }

  final String text;
  final List<String> options;
  final int answer;
}
