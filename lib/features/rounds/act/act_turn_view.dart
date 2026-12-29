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
import '../../../widgets/category_look.dart';
import '../../../widgets/countdown_ring.dart';
import '../../../widgets/fit.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/medal.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/player_avatar.dart';
import '../../../widgets/scroll_shade.dart';
import '../../../widgets/show_card.dart';
import '../../../widgets/show_title.dart';
import '../../../widgets/slab.dart';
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
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _flash == TiltAction.correct
                            ? Medal.icon(Icons.check_rounded, size: 150, core: SlabLook.right)
                            : Medal.icon(Icons.keyboard_double_arrow_left_rounded, size: 150, core: SlabLook.of(AppColors.orange, text: Colors.white)),
                        const SizedBox(height: 10),
                        ShowTitle.cream(_flash == TiltAction.correct ? 'صح!' : 'تخطّي', size: 84),
                      ],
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
              const GameIcon(emoji: '🤳', asset: GameArt.phone, size: 112).restless((a) => a.rotate(begin: -.04, end: .04, duration: 900.ms)),
              const SizedBox(height: 8),
              const ShowTitle('حط الجوال على جبينك', size: 40),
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
        TopBar(children: [PlayerChip(_player), _Guessed(_guessed)]),
        if (_twist != null) ...[
          const SizedBox(height: 10),
          Slab(
            look: SlabLook.of(AppColors.coral, text: Colors.white),
            radius: 18,
            depth: 4,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Text('${_twist.emoji} ${_twist.label}', style: AppText.button.copyWith(fontSize: 21, color: Colors.white)),
          ),
        ],
        // The word on a card as big as the room for it, with the clock on its
        // edge: it is read from the other side of the majlis.
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 440),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 52, bottom: 14),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                      child: _WordCard(key: ValueKey(_word.id), word: _word),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    child: CountdownRing(controller: _timer, seconds: PartyNumbers.actSeconds, urgentFrom: 10, onTimeUp: _timeUp, size: 92),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Fallback for phones without a sensor, or a friend tapping for you.
        Row(
          children: [
            Expanded(
              child: BigButton(label: 'تخطّي', icon: Icons.keyboard_double_arrow_left_rounded, height: 64, onPressed: () => _act(TiltAction.skip)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: BigButton(
                label: 'صح',
                icon: Icons.check_rounded,
                color: AppColors.turquoise,
                textColor: AppColors.ink,
                height: 64,
                onPressed: () => _act(TiltAction.correct),
              ),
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
    return Column(
      children: [
        const SizedBox(height: 16),
        const ScreenTitle('خلص الوقت!', art: GameArt.alarm, size: 40).animate().fadeIn().slideY(begin: -.4),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: good ? ShowTitle('+$_points', size: 66) : ShowTitle.cream('+$_points', size: 66),
        ).animate().scale(begin: const Offset(.3, .3), curve: Curves.elasticOut, duration: 900.ms),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: _TurnCard(player: _player, words: _log).animate().fadeIn(duration: 200.ms).scaleXY(begin: .85, curve: Curves.easeOutBack, duration: 450.ms),
          ),
        ),
        const SizedBox(height: 8),
        HostRow(mood: good ? HostMood.celebrating : HostMood.facepalm, line: _doneLine),
        const SizedBox(height: 10),
        NextButton(game: g, last: g.isLastTurn, label: 'اللي بعده', onPressed: () => ref.read(gameProvider.notifier).endTurn()),
        const SizedBox(height: 14),
      ],
    );
  }
}

/// What came out of a turn: whose it was, and all its words on the paper.
class _TurnCard extends StatelessWidget {
  const _TurnCard({required this.player, required this.words});
  final Player player;

  /// Each with whether it was guessed.
  final List<(ActWord, bool)> words;

  /// How big the portrait is, how far it leans out over the card, and how high
  /// the band is that it is on.
  static const _face = 96.0, _out = 30.0, _band = 58.0;

  @override
  Widget build(BuildContext context) {
    final got = words.where((w) => w.$2).length;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _out),
          child: ShowCard(
            color: player.color,
            fit: CardFit.shrink,
            high: _band,
            band: Padding(
              padding: const EdgeInsetsDirectional.only(start: _face + 8, end: 10),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ShowTitle.cream(got == 0 ? 'ولا كلمة!' : '${player.name} حزّر ${count(got, 'كلمة', 'كلمتين', 'كلمات')}', size: 26),
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
            child: ScrollShade(
              color: SlabLook.paper.light,
              child: SingleChildScrollView(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 9,
                  children: [
                    if (words.isEmpty) Text('ولا كلمة…', style: AppText.big.copyWith(color: AppColors.ink)),
                    for (final (i, (w, ok)) in words.indexed) _word(w.text, ok).animate(delay: (200 + 60 * i).ms).fadeIn().scale(begin: const Offset(.7, .7)),
                  ],
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          start: 14,
          child: PortraitMedal(emoji: player.emoji, avatar: player.avatar, color: player.color, size: _face, rays: 0),
        ),
      ],
    );
  }

  static Widget _word(String text, bool got) {
    final look = got ? SlabLook.right : const SlabLook(light: Color(0xFFF3E1C2), face: Color(0xFFE2C79A), side: Color(0xFFAF8450), text: Color(0xFF7A5A38));
    return Slab(
      look: look,
      radius: 18,
      depth: 4,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 14, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(got ? Icons.check_circle_rounded : Icons.keyboard_double_arrow_left_rounded, size: 23, color: look.text),
          Flexible(
            child: Text(text, style: AppText.body.copyWith(fontSize: 19, height: 1.3, color: look.text)),
          ),
        ],
      ),
    );
  }
}

/// How many words they have got so far.
class _Guessed extends StatelessWidget {
  const _Guessed(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.night,
    radius: 20,
    depth: 3,
    padding: const EdgeInsetsDirectional.fromSTEB(4, 2, 14, 2),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Medal.icon(Icons.check_rounded, size: 30, look: SlabLook.right),
        Text('$count', style: AppText.big.copyWith(fontSize: 24, height: 1.3)),
      ],
    ),
  ).animate(key: ValueKey(count)).scaleXY(begin: count == 0 ? 1 : 1.3, end: 1, duration: 500.ms, curve: Curves.elasticOut);
}

/// The word that the majlis acts out.
class _WordCard extends StatelessWidget {
  const _WordCard({super.key, required this.word});
  final ActWord word;

  @override
  Widget build(BuildContext context) {
    final look = CategoryLook.of(word.category);
    return TopicCard(
      color: look.color,
      label: CategoryLook.nameIn(word.categoryLabel),
      art: look.art,
      artHigh: 84,
      clock: 96,
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(word.text, style: AppText.logo.copyWith(fontSize: 110, color: AppColors.ink, height: 1.3)),
        ),
      ),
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
    return TopicCard(
      color: const Color(0xFFDD4250),
      label: 'تحدّي هالدور',
      art: GameArt.lightning,
      fit: CardFit.hug,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Column(
        children: [
          Text('${twist.emoji} ${twist.label}', style: AppText.logo.copyWith(fontSize: 33, height: 1.3, color: const Color(0xFFC22F40))),
          Text(
            twist.rule,
            style: AppText.body.copyWith(color: AppColors.ink),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text('كل كلمة بـ$points', style: AppText.body.copyWith(fontSize: 17, color: const Color(0xFFA2501A))),
        ],
      ),
    ).animate().scale(begin: const Offset(.6, .6), curve: Curves.elasticOut, duration: 900.ms).shake(delay: 900.ms, hz: 4, rotation: .03);
  }
}

class _TiltHint extends StatelessWidget {
  const _TiltHint();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData way, String text, SlabLook look, double dir) => Expanded(
      child: Slab(
        look: SlabLook.violet,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Medal.icon(way, size: 50, look: look).restless((a) => a.moveY(begin: -2 * dir, end: 5 * dir, duration: 600.ms, curve: Curves.easeInOut)),
            const SizedBox(height: 7),
            Text(text, style: AppText.body.copyWith(fontSize: 18, height: 1.2)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        item(Icons.arrow_downward_rounded, 'ميّل لتحت = صح', SlabLook.right, 1),
        const SizedBox(width: 12),
        item(Icons.arrow_upward_rounded, 'ميّل لفوق = تخطّي', SlabLook.of(AppColors.orange, text: Colors.white), -1),
      ],
    );
  }
}
