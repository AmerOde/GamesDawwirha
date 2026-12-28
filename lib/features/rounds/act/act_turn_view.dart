import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../content/question_bank.dart';
import '../../../core/numbers.dart';
import '../../../core/sfx.dart';
import '../../../core/theme.dart';
import '../../../game/game_controller.dart';
import '../../../game/models.dart';
import '../../../game/titles.dart' show count;
import '../../../widgets/big_button.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/countdown_ring.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/show_title.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'act_lines.dart';
import 'act_round.dart';

enum _Stage { ready, countdown, playing, done }

enum TiltAction { correct, skip }

/// Turns accelerometer readings into tilt gestures for the phone held on the
/// forehead, screen facing the room (GAME_DESIGN.md §4).
///
/// Upright on the forehead, gravity runs along the phone's y axis and z is
/// near 0. Nodding down turns the screen to the floor (z → −9.8): correct.
/// Tilting back turns it to the ceiling (z → +9.8): skip. After each gesture
/// the phone has to come back upright before the next one counts, and it has
/// to be upright once before anything counts at all, so a phone lying flat
/// on the table never fires.
class TiltDetector {
  TiltDetector({this.fire = 7, this.rearm = 4});
  final double fire;
  final double rearm;
  bool _armed = false;

  bool get armed => _armed;

  /// The phone left the forehead: nothing counts until it is back up there.
  void rest() => _armed = false;

  TiltAction? feed(double z) {
    if (z.abs() < rearm) {
      _armed = true;
      return null;
    }
    if (!_armed) return null;
    if (z < -fire) {
      _armed = false;
      return TiltAction.correct;
    }
    if (z > fire) {
      _armed = false;
      return TiltAction.skip;
    }
    return null;
  }
}

/// One مثّلها turn: the player holds the phone on their forehead while the
/// majlis acts out words, 60 seconds, a point per word guessed.
class ActTurnView extends ConsumerStatefulWidget {
  const ActTurnView({super.key, required this.game});
  final GameState game;

  @override
  ConsumerState<ActTurnView> createState() => _ActTurnViewState();
}

class _ActTurnViewState extends ConsumerState<ActTurnView> with PausableState {
  late final Player _player = widget.game.currentPlayer;
  final _timer = CountdownController();
  final _tilt = TiltDetector();
  StreamSubscription<AccelerometerEvent>? _sensor;

  _Stage _stage = _Stage.ready;
  late ActWord _word;
  final _log = <(ActWord, bool)>[];
  TiltAction? _flash;
  Timer? _flashTimer;
  int _points = 0;
  late final ActTwist? _twist = widget.game.twist;
  late final String _readyLine = HostLines.pick(_twist == null ? ActLines.ready : ActLines.twist);
  String _doneLine = '';

  int get _guessed => _log.where((e) => e.$2).length;

  void _startCountdown() => setState(() => _stage = _Stage.countdown);

  void _startPlaying() {
    _word = ref.read(gameProvider.notifier).drawWord();
    setState(() => _stage = _Stage.playing);
    Sfx.instance.play(Sound.whoosh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _timer.start());
    if (!kIsWeb) {
      try {
        _sensor = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
          (e) {
            final a = _tilt.feed(e.z);
            if (a != null) _act(a);
          },
          onError: (_) {}, // no sensor: the buttons still work
          cancelOnError: true,
        );
      } catch (_) {}
    }
  }

  void _act(TiltAction a) {
    if (_stage != _Stage.playing || _flash != null) return;
    if (PauseScope.maybeOf(context)?.paused ?? false) return;
    final right = a == TiltAction.correct;
    _log.add((_word, right));
    if (right) {
      Sfx.instance
        ..play(Sound.correct)
        ..medium();
    } else {
      Sfx.instance
        ..play(Sound.whoosh)
        ..light();
    }
    setState(() => _flash = a);
    _flashTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted || _stage != _Stage.playing) return;
      setState(() {
        _flash = null;
        _word = ref.read(gameProvider.notifier).drawWord();
      });
    });
  }

  // The ring holds the time. After a pause the phone is in someone's hand:
  // it goes back up to the forehead before a tilt counts again.
  @override
  bool get running => _stage == _Stage.playing;
  @override
  void hold() {}
  @override
  void release() => _tilt.rest();

  void _timeUp() {
    if (_stage != _Stage.playing) return;
    _sensor?.cancel();
    _flashTimer?.cancel();
    _points = ref.read(gameProvider.notifier).recordAct(_guessed);
    _doneLine = HostLines.pick(_guessed > 0 ? ActLines.good : ActLines.bad, _player.name);
    setState(() {
      _flash = null;
      _stage = _Stage.done;
    });
    if (_guessed > 0) Sfx.instance.play(Sound.win);
  }

  @override
  void dispose() {
    _sensor?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = switch (_flash) {
      TiltAction.correct => const Color(0xFF17A889),
      TiltAction.skip => const Color(0xFFE07B2E),
      null => null,
    };
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          NightBackground(
            scene: const ActRound().scene,
            glow: _player.color,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: switch (_stage) {
                  _Stage.ready => _ready(),
                  _Stage.countdown => CountdownSplash(caption: 'الجوال على الجبين!', onDone: _startPlaying),
                  _Stage.playing => _playing(),
                  _Stage.done => _done(),
                },
              ),
            ),
          ),
          // Full-screen color flash so the room sees the result from afar.
          IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              color: bg ?? Colors.transparent,
              alignment: Alignment.center,
              child: _flash == null
                  ? null
                  : Text(
                      _flash == TiltAction.correct ? 'صح! ✅' : 'تخطّي ⏭️',
                      style: AppText.logo.copyWith(fontSize: 76, color: Colors.white),
                    ).animate().scale(begin: const Offset(.5, .5), curve: Curves.easeOutBack, duration: 300.ms),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ready() {
    final g = widget.game;
    return Column(
      children: [
        const SizedBox(height: 12),
        TopBar(
          children: [
            PlayerChip(_player, score: g.scoreOf(_player)),
            InfoChip(text: 'دور ${g.turnIndex + 1}/${g.turnOrder.length}'),
          ],
        ),
        Expanded(
          child: Middle(
            children: [
              const GameIcon(
                emoji: '🤳',
                asset: GameArt.phone,
                size: 112,
              ).animate(onPlay: (c) => c.repeat(reverse: true)).rotate(begin: -.04, end: .04, duration: 900.ms),
              const SizedBox(height: 8),
              Text(
                'حط الجوال على جبينك',
                style: AppText.logo.copyWith(fontSize: 40, color: AppColors.gold),
                textAlign: TextAlign.center,
              ),
              const Text('والشاشة لجهة الربع، لا تطالع فيها!', style: AppText.body, textAlign: TextAlign.center),
              const SizedBox(height: 22),
              if (_twist != null) _TwistBanner(twist: _twist, points: PartyNumbers.twistPoints * g.multiplier) else const _TiltHint(),
            ],
          ),
        ),
        HostRow(mood: HostMood.happy, line: _readyLine),
        const SizedBox(height: 12),
        BigButton(label: 'جاهز! ابدأ', icon: Icons.play_arrow_rounded, color: AppColors.turquoise, textColor: AppColors.ink, onPressed: _startCountdown),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _playing() {
    return Column(
      children: [
        const SizedBox(height: 10),
        TopBar(
          children: [
            InfoChip(text: '✅ $_guessed', color: AppColors.turquoise),
            CountdownRing(controller: _timer, seconds: PartyNumbers.actSeconds, urgentFrom: 10, onTimeUp: _timeUp, size: 78),
            PlayerChip(_player),
          ],
        ),
        if (_twist != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: AppColors.coral, borderRadius: BorderRadius.circular(16)),
            child: Text('${_twist.emoji} ${_twist.label}', style: AppText.button.copyWith(fontSize: 22, color: Colors.white)),
          ),
        ],
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
          child: Text(_word.categoryLabel, style: AppText.body.copyWith(color: AppColors.sand)),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: FittedBox(
            key: ValueKey(_word.id),
            fit: BoxFit.scaleDown,
            child: Text(_word.text, style: AppText.logo.copyWith(fontSize: 96, color: AppColors.cream, height: 1.3)),
          ),
        ),
        const Spacer(),
        // Fallback for phones without a sensor, or a friend tapping for you.
        Row(
          children: [
            Expanded(
              child: BigButton(label: 'تخطّي ⏭️', color: AppColors.orange, height: 64, onPressed: () => _act(TiltAction.skip)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BigButton(label: 'صح ✅', color: AppColors.turquoise, textColor: AppColors.ink, height: 64, onPressed: () => _act(TiltAction.correct)),
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _done() {
    final g = widget.game;
    final good = _guessed > 0;
    final last = g.isLastTurn;
    return Column(
      children: [
        const SizedBox(height: 16),
        const ScreenTitle('خلص الوقت!', art: GameArt.alarm, size: 40).animate().fadeIn().slideY(begin: -.4),
        const SizedBox(height: 6),
        Text(
          '+$_points',
          textDirection: TextDirection.ltr,
          style: AppText.logo.copyWith(fontSize: 64, color: good ? AppColors.gold : AppColors.sand),
        ).animate().scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 900.ms),
        Text(_guessed == 0 ? 'ولا كلمة!' : '${_player.name} حزّر ${count(_guessed, 'كلمة', 'كلمتين', 'كلمات')}', style: AppText.body),
        const SizedBox(height: 12),
        Expanded(
          child: _log.isEmpty
              ? const Center(child: Text('ولا كلمة…', style: AppText.big))
              : SingleChildScrollView(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (i, (w, ok)) in _log.indexed)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: ok ? AppColors.turquoise.withValues(alpha: .22) : Colors.white.withValues(alpha: .06),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ok ? AppColors.turquoise : Colors.white24, width: 2),
                          ),
                          child: Text('${ok ? '✅' : '⏭️'} ${w.text}', style: AppText.body.copyWith(fontSize: 18, color: ok ? AppColors.cream : AppColors.sand)),
                        ).animate(delay: (60 * i).ms).fadeIn().scale(begin: const Offset(.7, .7)),
                    ],
                  ),
                ),
        ),
        HostRow(mood: good ? HostMood.celebrating : HostMood.facepalm, line: _doneLine),
        const SizedBox(height: 10),
        BigButton(
          label: last ? roundEndLabel(g) : 'اللي بعده',
          icon: last ? null : Icons.arrow_forward_rounded,
          color: last ? AppColors.gold : AppColors.orange,
          textColor: last ? AppColors.ink : Colors.white,
          height: 60,
          onPressed: () => ref.read(gameProvider.notifier).endTurn(),
        ),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// The turn's twist, big enough for the whole room to read.
class _TwistBanner extends StatelessWidget {
  const _TwistBanner({required this.twist, required this.points});
  final ActTwist twist;

  /// What each word is worth, the last round's double included.
  final int points;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.coral.withValues(alpha: .18),
        border: Border.all(color: AppColors.coral, width: 2.5),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Text('🎲 تحدّي هالدور', style: AppText.small.copyWith(color: AppColors.sand)),
          const SizedBox(height: 2),
          Text('${twist.emoji} ${twist.label}', style: AppText.logo.copyWith(fontSize: 34, color: AppColors.cream)),
          Text(twist.rule, style: AppText.body, textAlign: TextAlign.center),
          const SizedBox(height: 4),
          Text('كل كلمة بـ$points', style: AppText.small.copyWith(color: AppColors.gold)),
        ],
      ),
    ).animate().scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 900.ms).shake(delay: 900.ms, hz: 4, rotation: .03);
  }
}

class _TiltHint extends StatelessWidget {
  const _TiltHint();

  @override
  Widget build(BuildContext context) {
    Widget item(String emoji, String text, Color c, double dir) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: c.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c, width: 2),
        ),
        child: Column(
          children: [
            Text(
              emoji,
              style: const TextStyle(fontSize: 34),
            ).animate(onPlay: (ctl) => ctl.repeat(reverse: true)).moveY(begin: 0, end: 8 * dir, duration: 600.ms, curve: Curves.easeInOut),
            Text(text, style: AppText.body.copyWith(fontSize: 18)),
          ],
        ),
      ),
    );
    return Row(
      children: [item('👇', 'ميّل لتحت = صح', AppColors.turquoise, 1), const SizedBox(width: 12), item('👆', 'ميّل لفوق = تخطّي', AppColors.orange, -1)],
    );
  }
}
