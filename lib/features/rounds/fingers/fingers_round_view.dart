import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/show_title.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'fingers_lines.dart';
import 'fingers_round.dart';

/// Fingers needed before a challenge starts. A build flag lowers it so the
/// round can be tried on an emulator, which has a single pointer.
const minFingers = int.fromEnvironment('FINGERS_MIN', defaultValue: 2);

enum _Stage { play, judge, judged }

/// ✋ حطّ إصبعك: the phone lies in the middle, everyone puts a finger on it,
/// and سلّوم runs a quick challenge. The screen only knows where the winning
/// finger is, so the group then taps whose finger it was.
class FingersRoundView extends ConsumerStatefulWidget {
  const FingersRoundView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<FingersRoundView> createState() => _FingersRoundViewState();
}

class _FingersRoundViewState extends ConsumerState<FingersRoundView> {
  late final List<FingerGame> _games = ref.read(gameProvider.notifier).drawFingerGames();
  int _i = 0;
  _Stage _stage = _Stage.play;
  bool? _won;
  bool _clear = false;
  Player? _winner;
  int _points = 0;
  late String _line = HostLines.pick(FingersLines.gather);
  HostMood _mood = HostMood.happy;

  FingerGame get _game => _games[_i];
  bool get _last => _i == _games.length - 1;

  void _say(String line, HostMood mood) {
    if (!mounted) return;
    setState(() {
      _line = line;
      _mood = mood;
    });
  }

  void _finished(bool won) => setState(() => _won = won);

  void _judge(Player? p) {
    _points = ref.read(gameProvider.notifier).recordFinger(_game, p);
    Sfx.instance
      ..play(p == null ? Sound.wrong : Sound.correct)
      ..medium();
    setState(() {
      _winner = p;
      _stage = _Stage.judged;
      _line = p == null ? HostLines.pick(FingersLines.none) : HostLines.pick(FingersLines.got, p.name);
      _mood = p == null ? HostMood.sad : HostMood.celebrating;
    });
  }

  void _next() {
    if (_last) {
      ref.read(gameProvider.notifier).finishRound();
      return;
    }
    setState(() {
      _i++;
      _stage = _Stage.play;
      _won = null;
      _clear = false;
      _winner = null;
      _line = HostLines.pick(FingersLines.gather);
      _mood = HostMood.happy;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(gameProvider) ?? widget.game;
    return Material(
      type: MaterialType.transparency,
      child: NightBackground(
        scene: const FingersRound().scene,
        glow: _winner?.color,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const SizedBox(height: 12),
                Row(
                  children: [
                    RoundChip(g.round, art: const FingersRound().art),
                    const Spacer(),
                    _Dots(count: _games.length, index: _i),
                  ],
                ),
                const SizedBox(height: 10),
                _RuleBanner(key: ValueKey(_i), game: _game, multiplier: g.multiplier),
                const SizedBox(height: 10),
                Expanded(child: _body(g)),
                const SizedBox(height: 8),
                HostRow(mood: _mood, line: _line, size: fitted(context, 70, 84)),
                const SizedBox(height: 8),
                SizedBox(height: 62, child: _button(g)),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(GameState g) {
    switch (_stage) {
      case _Stage.play:
        return FingerArena(key: ValueKey('arena-$_i'), game: _game, onSay: _say, onFinished: _finished, onClear: () => setState(() => _clear = true));
      case _Stage.judge:
        return Column(
          children: [
            const ScreenTitle('إصبع مين كان؟', art: GameArt.crown, size: 32).animate().fadeIn().slideY(begin: -.3),
            const SizedBox(height: 8),
            Expanded(
              child: PlayerGrid(
                players: g.roster,
                itemBuilder: (p, avatar) => PlayerPick(player: p, size: avatar * .8, onTap: () => _judge(p)),
              ),
            ),
          ],
        );
      case _Stage.judged:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_winner != null) ...[
              PlayerAvatar(
                emoji: _winner!.emoji,
                avatar: _winner!.avatar,
                color: _winner!.color,
                size: 110,
                glow: true,
                ring: AppColors.gold,
              ).animate().scale(begin: const Offset(0, 0), curve: Curves.elasticOut, duration: 900.ms),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_winner!.name, style: AppText.logo.copyWith(fontSize: 40, color: _winner!.color)),
                    const SizedBox(width: 12),
                    Text(
                      '+$_points',
                      textDirection: TextDirection.ltr,
                      style: AppText.logo.copyWith(fontSize: 40, color: AppColors.gold),
                    ),
                  ],
                ),
              ).animate().fadeIn().slideY(begin: .4),
            ] else
              const Salloum(mood: HostMood.facepalm, size: 140).animate().shake(),
          ],
        );
    }
  }

  Widget? _button(GameState g) {
    switch (_stage) {
      case _Stage.play:
        if (_won == null || !_clear) return null;
        if (_won!) {
          return BigButton(
            label: 'إصبع مين؟ 👑',
            color: AppColors.gold,
            textColor: AppColors.ink,
            height: 60,
            onPressed: () {
              Sfx.instance.play(Sound.pop);
              setState(() {
                _stage = _Stage.judge;
                _line = 'صاحب الإصبع الفايز يرفع يده 🙋';
                _mood = HostMood.thinking;
              });
            },
          ).animate().fadeIn(duration: 200.ms).slideY(begin: .6, curve: Curves.easeOutBack);
        }
        return _nextButton(g);
      case _Stage.judge:
        return null;
      case _Stage.judged:
        return _nextButton(g);
    }
  }

  Widget _nextButton(GameState g) => BigButton(
    label: _last ? roundEndLabel(g) : 'التحدي الجاي',
    icon: _last ? null : Icons.arrow_forward_rounded,
    color: _last ? AppColors.gold : AppColors.orange,
    textColor: _last ? AppColors.ink : Colors.white,
    height: 60,
    onPressed: _next,
  ).animate().fadeIn(duration: 200.ms).slideY(begin: .6, curve: Curves.easeOutBack);
}

class _RuleBanner extends StatelessWidget {
  const _RuleBanner({super.key, required this.game, required this.multiplier});
  final FingerGame game;
  final int multiplier;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold, width: 3),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${game.emoji} ${game.label}', style: AppText.logo.copyWith(fontSize: 28, color: AppColors.ink, height: 1.3)),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '+${game.points * multiplier}',
                  textDirection: TextDirection.ltr,
                  style: AppText.button.copyWith(fontSize: 17, color: Colors.white),
                ),
              ),
            ],
          ),
          Text(
            game.rule,
            style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ).animate().fadeIn(duration: 250.ms).slideX(begin: -.15, curve: Curves.easeOutCubic);
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 22 : 10,
            height: 10,
            decoration: BoxDecoration(
              color: i < index ? AppColors.turquoise : (i == index ? AppColors.gold : Colors.white24),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
      ],
    );
  }
}

// The arena ------------------------------------------------------------

enum _Phase { gather, armed, go, bomb, boom, luck, done }

class _Finger {
  _Finger(this.pos, this.color);
  Offset pos;
  final Color color;

  /// Lifted too early (⚡) or still down when the bomb went off (💣).
  bool out = false;

  /// Lifted in time during 💣: the order it came off in (1 = first).
  int? liftedAt;
  bool winner = false;
}

/// The touch surface for one challenge. Tracks every finger on it and
/// reports the outcome; the parent decides what happens next.
class FingerArena extends StatefulWidget {
  const FingerArena({super.key, required this.game, required this.onSay, required this.onFinished, required this.onClear, this.random});

  final FingerGame game;
  final void Function(String line, HostMood mood) onSay;

  /// Called once: true when a finger won.
  final ValueChanged<bool> onFinished;

  /// Called once the challenge is over and no finger is left on the screen.
  final VoidCallback onClear;
  final Random? random;

  @override
  State<FingerArena> createState() => FingerArenaState();
}

@visibleForTesting
class FingerArenaState extends State<FingerArena> {
  late final Random _rnd = widget.random ?? Random();
  final _fingers = <int, _Finger>{};

  /// Every pointer on the screen, tracked or not.
  final _down = <int>{};
  _Phase _phase = _Phase.gather;
  Timer? _stable;
  Timer? _timer;

  /// Time the bomb has ticked for, counted from its own timers so it follows
  /// the test clock too.
  int _bombMs = 0;
  int _lifts = 0;
  int? _spot;
  bool _clearSent = false;

  @override
  void dispose() {
    _stable?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Iterable<_Finger> get _alive => _fingers.values.where((f) => !f.out && f.liftedAt == null);

  // Pointers -------------------------------------------------------------

  void _press(PointerDownEvent e) {
    _down.add(e.pointer);
    if (_phase != _Phase.gather) return;
    _fingers[e.pointer] = _Finger(e.localPosition, playerColors[_fingers.length % playerColors.length]);
    Sfx.instance
      ..play(Sound.pop)
      ..tap();
    _restartStable();
    setState(() {});
  }

  void _move(PointerMoveEvent e) {
    final f = _fingers[e.pointer];
    if (f == null) return;
    setState(() => f.pos = e.localPosition);
  }

  void _up(PointerEvent e) {
    _down.remove(e.pointer);
    final f = _fingers[e.pointer];
    switch (_phase) {
      case _Phase.gather:
        if (_fingers.remove(e.pointer) != null) {
          _recolor();
          _restartStable();
        }
      case _Phase.armed:
        if (f != null && !f.out) {
          f.out = true;
          Sfx.instance
            ..play(Sound.wrong)
            ..light();
          widget.onSay('بدري! 😂 هذا طاح', HostMood.facepalm);
          if (_alive.isEmpty) _finish(null);
        }
      case _Phase.go:
        if (f != null && !f.out) _finish(f);
      case _Phase.bomb:
        if (f != null && f.liftedAt == null && !f.out) {
          f.liftedAt = ++_lifts;
          Sfx.instance.tap();
          if (_alive.isEmpty) _finish(f);
        }
      case _Phase.luck:
        if (f != null && !f.out) {
          f.out = true;
          if (_alive.isEmpty) _finish(null);
        }
      case _Phase.boom || _Phase.done:
        break;
    }
    _checkClear();
    if (mounted) setState(() {});
  }

  /// Keeps the colors in order while players are still placing fingers.
  void _recolor() {
    final kept = _fingers.entries.toList();
    _fingers
      ..clear()
      ..addEntries([for (final (i, e) in kept.indexed) MapEntry(e.key, _Finger(e.value.pos, playerColors[i % playerColors.length]))]);
  }

  void _checkClear() {
    if (_phase == _Phase.done && _down.isEmpty && !_clearSent) {
      _clearSent = true;
      widget.onClear();
    }
  }

  // Flow ---------------------------------------------------------------

  /// Starts once enough fingers have stayed put for a moment.
  void _restartStable() {
    _stable?.cancel();
    if (_fingers.length < minFingers) return;
    _stable = Timer(const Duration(milliseconds: 1600), _begin);
  }

  void _begin() {
    if (!mounted || _phase != _Phase.gather || _fingers.length < minFingers) return;
    switch (widget.game) {
      case FingerGame.reaction:
        setState(() => _phase = _Phase.armed);
        widget.onSay(HostLines.pick(FingersLines.wait), HostMood.thinking);
        _timer = Timer(Duration(milliseconds: 2000 + _rnd.nextInt(3500)), () {
          if (!mounted || _phase != _Phase.armed) return;
          Sfx.instance
            ..play(Sound.whoosh)
            ..heavy();
          setState(() => _phase = _Phase.go);
          widget.onSay('شيلوا!!! ⚡', HostMood.shocked);
        });
      case FingerGame.bomb:
        setState(() => _phase = _Phase.bomb);
        widget.onSay(HostLines.pick(FingersLines.bomb), HostMood.thinking);
        _tick(5000 + _rnd.nextInt(7000));
      case FingerGame.luck:
        setState(() {
          _phase = _Phase.luck;
          _spot = _fingers.keys.first;
        });
        widget.onSay(HostLines.pick(FingersLines.luck), HostMood.thinking);
        _hop(70);
    }
  }

  /// The bomb ticks faster as time passes, then goes off after [fuse] ms.
  void _tick(int fuse) {
    if (!mounted || _phase != _Phase.bomb) return;
    if (_bombMs >= fuse) {
      _explode();
      return;
    }
    Sfx.instance.play(Sound.tick);
    final gap = max(160, 650 - _bombMs ~/ 16);
    _timer = Timer(Duration(milliseconds: gap), () {
      _bombMs += gap;
      _tick(fuse);
    });
  }

  void _explode() {
    for (final f in _alive.toList()) {
      f.out = true;
    }
    Sfx.instance
      ..play(Sound.timeup)
      ..heavy();
    final safe = _fingers.values.where((f) => f.liftedAt != null).toList()..sort((a, b) => a.liftedAt!.compareTo(b.liftedAt!));
    setState(() => _phase = _Phase.boom);
    // A beat on the explosion before the winner lights up.
    _timer = Timer(const Duration(milliseconds: 900), () => _finish(safe.isEmpty ? null : safe.last));
  }

  /// The luck spotlight jumps between fingers, slowing down, then stops.
  void _hop(double gap) {
    if (!mounted || _phase != _Phase.luck) return;
    final pool = [
      for (final e in _fingers.entries)
        if (!e.value.out) e.key,
    ];
    if (pool.isEmpty) return;
    if (gap > 430) {
      _finish(_fingers[_spot] != null && !_fingers[_spot]!.out ? _fingers[_spot] : _fingers[pool[_rnd.nextInt(pool.length)]]);
      return;
    }
    final others = pool.where((k) => k != _spot).toList();
    setState(() => _spot = others.isEmpty ? pool.first : others[_rnd.nextInt(others.length)]);
    Sfx.instance.play(Sound.tick);
    _timer = Timer(Duration(milliseconds: gap.round()), () => _hop(gap * 1.13));
  }

  void _finish(_Finger? winner) {
    if (!mounted || _phase == _Phase.done) return;
    _timer?.cancel();
    winner?.winner = true;
    setState(() => _phase = _Phase.done);
    if (winner != null) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
      widget.onSay(HostLines.pick(FingersLines.win), HostMood.celebrating);
    } else {
      Sfx.instance.play(Sound.wrong);
      widget.onSay(HostLines.pick(widget.game == FingerGame.bomb ? FingersLines.boom : FingersLines.none), HostMood.sad);
    }
    widget.onFinished(winner != null);
    _checkClear();
  }

  // Drawing ------------------------------------------------------------

  Color get _bg => switch (_phase) {
    _Phase.armed => const Color(0xFF7A1E3A),
    _Phase.go => const Color(0xFF1E8C5A),
    _Phase.boom => const Color(0xFFE5532F),
    _ => Colors.white.withValues(alpha: .06),
  };

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _press,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedContainer(
        duration: Duration(milliseconds: _phase == _Phase.go ? 60 : 300),
        decoration: BoxDecoration(
          color: _bg,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: _phase == _Phase.done ? AppColors.gold : Colors.white24, width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: IgnorePointer(child: Center(child: _center())),
              ),
              for (final e in _fingers.entries) _dot(e.key, e.value),
            ],
          ),
        ),
      ),
    );
  }

  Widget _center() {
    final big = AppText.logo.copyWith(fontSize: 44, height: 1.3);
    switch (_phase) {
      case _Phase.gather:
        final n = _fingers.length;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '✋',
              style: TextStyle(fontSize: 80),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).moveY(begin: -6, end: 6, duration: 700.ms, curve: Curves.easeInOut),
            Text(n == 0 ? 'حطّوا أصابعكم هنا' : '$n ${n == 1 ? 'إصبع' : 'أصابع'}', style: big.copyWith(fontSize: 34)),
            Text(n < minFingers ? 'نحتاج $minFingers على الأقل' : 'ثبّتوا… بنبدأ 🔒', style: AppText.body.copyWith(color: AppColors.sand)),
          ],
        );
      case _Phase.armed:
        return Text('🔴 لا تشيلون!', style: big).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.06, duration: 500.ms);
      case _Phase.go:
        return Text('⚡ شيلوا!!', style: big.copyWith(fontSize: 60)).animate().scale(begin: const Offset(1.8, 1.8), duration: 200.ms);
      case _Phase.bomb:
        return const Text(
          '💣',
          style: TextStyle(fontSize: 110),
        ).animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: .9, end: 1.12, duration: 300.ms).shake(hz: 6, rotation: .05);
      case _Phase.boom:
        return const Text('💥', style: TextStyle(fontSize: 150)).animate().scale(begin: const Offset(.2, .2), curve: Curves.elasticOut, duration: 700.ms);
      case _Phase.luck:
        return Text('🍀', style: big.copyWith(fontSize: 90)).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms);
      case _Phase.done:
        final won = _fingers.values.any((f) => f.winner);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // A winner wears the crown on their finger; nothing in the middle.
            if (!won) const Salloum(mood: HostMood.facepalm, size: 110),
            if (_down.isNotEmpty) Text('ارفعوا أصابعكم 👆', style: AppText.body.copyWith(color: AppColors.sand)),
          ],
        );
    }
  }

  Widget _dot(int pointer, _Finger f) {
    const size = 96.0;
    final spot = _phase == _Phase.luck && _spot == pointer;
    final safe = f.liftedAt != null && !f.winner;
    final Color fill;
    String? mark;
    if (f.winner) {
      fill = AppColors.gold;
    } else if (f.out) {
      fill = Colors.grey.shade700;
      mark = _phase == _Phase.boom || widget.game == FingerGame.bomb ? '💥' : '❌';
    } else if (spot) {
      fill = AppColors.gold;
    } else if (safe) {
      fill = f.color.withValues(alpha: .25);
      mark = '👍';
    } else {
      fill = f.color.withValues(alpha: .45);
    }
    Widget dot = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: f.winner || spot ? Colors.white : f.color, width: 5),
        boxShadow: [if (f.winner || spot) const BoxShadow(color: AppColors.gold, blurRadius: 30, spreadRadius: 6)],
      ),
      child: f.winner
          ? const GameIcon(emoji: '👑', asset: GameArt.bigCrown, size: 50)
          : mark == null
          ? null
          : Text(mark, style: const TextStyle(fontSize: 40)),
    );
    if (f.winner) {
      dot = dot.animate().scale(begin: const Offset(.6, .6), end: const Offset(1.3, 1.3), curve: Curves.elasticOut, duration: 900.ms);
    } else if (!f.out && !safe && _phase != _Phase.done) {
      dot = dot.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: .94, end: 1.06, duration: 600.ms);
    }
    return Positioned(
      key: ValueKey(pointer),
      left: f.pos.dx - size / 2,
      top: f.pos.dy - size / 2,
      child: IgnorePointer(child: dot),
    );
  }
}
