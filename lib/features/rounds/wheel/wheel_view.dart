import 'dart:math';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
import '../../../widgets/ink_stamp.dart';
import '../../../widgets/juice.dart';
import '../../../widgets/night_background.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/show_time.dart';
import '../../host/host_lines.dart';
import '../../host/salloum.dart';
import '../round_widgets.dart';
import 'dare_wheel.dart';
import 'verdict_scroll.dart';
import 'wheel_lines.dart';
import 'wheel_round.dart';
import 'wheel_set.dart';
import 'wheel_spin.dart';

enum _Stage { intro, spinning, dare, after }

/// عجلة الحكم, on the show stage: the lowest scorer spins for a light dare,
/// with the button or with a finger. The wheel stops, and the dare comes down
/// on a scroll. Doing it is free; "أعفيني" skips it for a cost
/// (GAME_DESIGN.md §4).
class WheelView extends ConsumerStatefulWidget {
  const WheelView({super.key, required this.game, this.random});
  final GameState game;
  final Random? random;

  @override
  ConsumerState<WheelView> createState() => _WheelViewState();
}

class _WheelViewState extends ConsumerState<WheelView> with TickerProviderStateMixin, PausableState {
  late final Player _player = widget.game.wheelPlayer!;
  late final List<DareItem> _dares = apart(ref.read(gameProvider.notifier).drawDares(PartyNumbers.wheelDares));
  late final double _slice = 2 * pi / _dares.length;
  late final _rnd = widget.random ?? Random();

  /// The wheel comes down on the stage.
  late final _arrival = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  /// From the press of the button to the dare on its scroll.
  late final _c = AnimationController(vsync: this)..addListener(() => _cues.at(_t));
  var _cues = Cues();

  /// The seal or the stamp on the paper.
  late final AnimationController _mark = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..addListener(() => _bangs.at(_mark.value * 900));
  var _bangs = Cues();
  late final Ticker _clock = createTicker(_tick);
  final _confetti = ConfettiController(duration: const Duration(milliseconds: 900));

  final _motion = WheelMotion();
  final _pointer = WheelPointer();

  _Stage _stage = _Stage.intro;
  late int _target;
  SpinPlan? _plan;
  bool _skipped = false;
  bool _still = false;

  /// Where a finger left the wheel. It begins with the pointer on the middle of
  /// a slice, clear of the pegs.
  late double _hand = -_slice / 2;

  late String _line = HostLines.pick(WheelLines.intro, _player.name);
  HostMood _mood = HostMood.normal;

  DareItem get _dare => _dares[_target];

  double get _t => _c.value * (_c.duration?.inMilliseconds ?? 0);

  @override
  void initState() {
    super.initState();
    _motion.turned = _hand;
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _arrive() : null);
  }

  void _arrive() {
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _motion.lights = WheelLights.landed;
      _arrival.value = 1;
      setState(() {});
      return;
    }
    _clock.start();
    _arrival.addListener(_thud);
    _arrival.forward();
  }

  double get _since => _arrival.value * _arrival.duration!.inMilliseconds;

  /// The wheel is on the floor: its lights go on, and سلّوم looks out of it.
  void _thud() {
    if (_since < WheelSet.down || _motion.lights != WheelLights.off) return;
    Sfx.instance
      ..play(Sound.slam)
      ..heavy();
    setState(() => _motion.lights = WheelLights.waiting);
  }

  Duration _last = Duration.zero;
  double _ticked = 0, _tapped = 0;

  /// Once a frame: the wheel goes on, its pegs push the pointer along.
  void _tick(Duration now) {
    final seconds = min((now - _last).inMicroseconds / 1e6, .25);
    _last = now;
    if (seconds <= 0) return;
    final from = _motion.turned, to = _plan == null ? _hand : _plan!.angle(_t);
    final gone = _pointer.follow(from: from, to: to, slice: _slice, seconds: seconds);
    _motion
      ..clock += seconds
      ..turned = to
      ..speed = _plan?.speed(_t) ?? 0
      ..lean = _pointer.lean
      ..show();
    if (gone == 0) return;
    // At full speed there are more pegs than anyone can hear.
    if (_motion.clock - _ticked > .055) {
      _ticked = _motion.clock;
      Sfx.instance.play(Sound.peg);
    }
    if (_motion.clock - _tapped > .09) {
      _tapped = _motion.clock;
      Sfx.instance.tap();
    }
  }

  // The spin ------------------------------------------------------------

  /// [way] is 1 clockwise, or -1 when a finger sent it the other way round.
  void _go({int way = 1, bool flicked = false}) {
    if (_stage != _Stage.intro) return;
    _target = _rnd.nextInt(_dares.length);
    final plan = SpinPlan.draw(slices: _dares.length, target: _target, random: _rnd, from: _hand, way: way, windUp: !flicked);
    final sfx = Sfx.instance;
    if (_still) {
      _motion
        ..turned = _hand = plan.to
        ..chosen = _target
        ..show();
      sfx.play(Sound.win);
      _reveal();
      return;
    }
    _cues = Cues([
      (plan.off, () => sfx.play(Sound.whoosh)),
      (
        plan.there,
        () {
          _motion
            ..chosen = _target
            ..lights = WheelLights.landed;
          setState(() => _mood = HostMood.laughing);
          sfx
            ..play(Sound.win)
            ..heavy();
        },
      ),
      (plan.there + WheelSet.falls, () => sfx.play(Sound.whoosh)),
      (
        plan.there + WheelSet.lands,
        () => sfx
          ..play(Sound.pop)
          ..medium(),
      ),
      (plan.there + WheelSet.opens, () => sfx.play(Sound.scroll)),
      (plan.there + WheelSet.opens + 200, _reveal),
    ]);
    _c.duration = Duration(milliseconds: plan.there + WheelSet.over);
    setState(() {
      _plan = plan;
      _stage = _Stage.spinning;
      _line = WheelLines.spinning;
      _mood = HostMood.shocked;
      _motion.lights = WheelLights.spinning;
    });
    sfx.medium();
    _c.forward(from: 0);
  }

  void _reveal() => setState(() {
    _stage = _Stage.dare;
    _line = _free ? HostLines.pick(WheelLines.pardon, _player.name) : WheelLines.dare;
    _mood = _free ? HostMood.celebrating : HostMood.sarcastic;
  });

  /// The wheel let them off: there is nothing to do, and nothing to pay for.
  bool get _free => _dare.kind == 'pardon';

  void _decide({required bool skipped}) {
    if (_stage != _Stage.dare) return;
    ref.read(gameProvider.notifier).recordDare(_player, skipped: skipped);
    final sfx = Sfx.instance;
    setState(() {
      _stage = _Stage.after;
      _skipped = skipped;
      _line = HostLines.pick(skipped ? WheelLines.skip : WheelLines.done);
      _mood = skipped ? HostMood.sad : HostMood.celebrating;
      _motion.lights = skipped ? WheelLights.low : WheelLights.party;
    });
    _bangs = Cues([
      (
        WheelSet.press,
        () {
          sfx
            ..play(Sound.stamp)
            ..heavy();
          if (!skipped) _confetti.play();
        },
      ),
      (WheelSet.press + 260, () => sfx.play(skipped ? Sound.wrong : Sound.correct)),
    ]);
    _still ? _mark.value = 1 : _mark.forward();
  }

  // A finger on the wheel -------------------------------------------------
  Offset _finger = Offset.zero;

  void _grab(Offset at) => _finger = at;

  void _drag(DragUpdateDetails d, double width) {
    final hub = DareWheel.hub * (width / DareWheel.size.width);
    double angle(Offset at) => (at - hub).direction;
    final by = (angle(d.localPosition) - angle(_finger) + pi) % (2 * pi) - pi;
    _finger = d.localPosition;
    // Across the middle there is no telling which way it goes.
    if ((_finger - hub).distance > width * .08) _hand += by;
    if (_still) {
      _motion
        ..turned = _hand
        ..show();
    }
  }

  void _fling(DragEndDetails d, double width) {
    final arm = _finger - DareWheel.hub * (width / DareWheel.size.width), v = d.velocity.pixelsPerSecond;
    if (arm.distance < 10) return;
    final speed = (arm.dx * v.dy - arm.dy * v.dx) / arm.distanceSquared;
    if (speed.abs() > 2.5) _go(way: speed > 0 ? 1 : -1, flicked: true);
  }

  // ------------------------------------------------------------------------
  @override
  bool get running => _c.isAnimating;
  @override
  void hold() => _c.stop();
  @override
  void release() => _c.forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // What comes later should be there when it comes.
    for (final picture in [DareWheel.face(HostMood.shocked), DareWheel.face(HostMood.laughing), const AssetImage(GameArt.wheelSeal)]) {
      precacheImage(picture, context, onError: (_, _) {});
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _arrival.dispose();
    _c.dispose();
    _mark.dispose();
    _confetti.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = ref.watch(gameProvider) ?? widget.game;
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, c) {
          final set = WheelSet(c.biggest, MediaQuery.paddingOf(context), host: fitted(context, 84, 100), there: _plan?.there ?? 0);
          return ClipRect(
            child: AnimatedBuilder(
              animation: Listenable.merge([_c, _arrival]),
              builder: (_, child) =>
                  Transform(transform: _plan == null ? set.jolt(_still ? 0 : swing(_since, WheelSet.down, fast: 38, calm: 10)) : set.camera(_t), child: child),
              child: NightBackground(
                scene: const WheelRound().scene,
                veil: SceneVeil.stage,
                child: Stack(fit: StackFit.expand, children: [..._wheel(set), _top(set, g), ..._verdict(set), _bottom(set)]),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _wheel(WheelSet set) {
    final box = set.wheel;
    return [
      Positioned.fill(child: CustomPaint(painter: WheelFloor(set, _arrival))),
      if (_stage != _Stage.intro)
        Positioned.fromRect(
          rect: Rect.fromCircle(center: set.hub, radius: 380),
          child: AnimatedBuilder(
            animation: _c,
            child: const SunRays(size: 760, rays: 16),
            builder: (_, child) => Opacity(opacity: _still ? 1 : span(_t, set.there, set.there + 200), child: child),
          ),
        ),
      Positioned.fromRect(
        rect: box,
        child: AnimatedBuilder(
          animation: _arrival,
          builder: (_, child) {
            final t = _since, fall = _still ? 1.0 : span(t, 220, WheelSet.down), give = _still ? 0.0 : swing(t, WheelSet.down, fast: 24, calm: 7);
            return Transform.translate(
              offset: Offset(0, -(1 - fall * fall) * (box.bottom + 40)),
              child: Transform.scale(scaleX: 1 + .05 * give, scaleY: 1 - .07 * give, alignment: Alignment.bottomCenter, child: child),
            );
          },
          child: GestureDetector(
            onPanStart: _stage == _Stage.intro ? (d) => _grab(d.localPosition) : null,
            onPanUpdate: _stage == _Stage.intro ? (d) => _drag(d, box.width) : null,
            onPanEnd: _stage == _Stage.intro ? (d) => _fling(d, box.width) : null,
            child: DareWheel(width: box.width, dares: _dares, motion: _motion, mood: _motion.lights == WheelLights.off ? null : _mood),
          ),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: WheelDust(set, _arrival))),
      ),
    ];
  }

  /// Whose turn it is, over the wheel.
  Widget _top(WheelSet set, GameState g) => Positioned(
    left: 22,
    right: 22,
    top: set.bars.top + 12,
    height: set.wheel.top - set.bars.top - 12,
    child: Column(
      children: [
        TopBar(
          children: [
            PlayerChip(_player, score: g.scoreOf(_player)),
            const RoundChip(RoundType.wheel, art: GameArt.wheel, color: AppColors.coral),
          ],
        ),
        Expanded(
          // It leaves when the scroll comes: his name is on there too.
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, child) =>
                Opacity(opacity: _stage == _Stage.intro ? 1 : 1 - (_still ? 1 : span(_t - set.there, WheelSet.falls - 200, WheelSet.falls)), child: child),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text('أقل نقاط يلفّ:', style: AppText.body.copyWith(color: AppColors.sand, height: 1.2)),
                    Text(
                      _player.name,
                      style: AppText.logo.copyWith(
                        fontSize: 50,
                        color: AppColors.gold,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 14),
                          Shadow(color: Colors.black, offset: Offset(0, 3), blurRadius: 1),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// The dark over the wheel, and the scroll in front of it.
  List<Widget> _verdict(WheelSet set) => [
    if (_plan != null || _still && _stage != _Stage.intro)
      Positioned.fill(
        child: AnimatedBuilder(
          animation: Listenable.merge([_c, _mark]),
          child: _paper(set),
          builder: (_, paper) {
            // What happens after the wheel has stopped.
            final t = _still ? WheelSet.over.toDouble() : _t - set.there;
            if (t < 0) return const SizedBox.shrink();
            final fall = span(t, WheelSet.falls, WheelSet.lands), give = _still ? 0.0 : swing(t, WheelSet.lands, fast: 20, calm: 6);
            final open = span(t, WheelSet.opens, WheelSet.opens + 520, Curves.easeOutCubic);
            final hit = _mark.isAnimating || _mark.isCompleted ? swing(_mark.value * 900, WheelSet.press, fast: 40, calm: 12) : 0.0;
            final sheet = set.scroll;
            return Stack(
              children: [
                IgnorePointer(
                  child: ColoredBox(
                    color: const Color(0xFF0B0620).withValues(alpha: .68 * span(t, WheelSet.falls - 200, WheelSet.lands)),
                    child: const SizedBox.expand(),
                  ),
                ),
                Center(
                  child: IgnorePointer(
                    child: ConfettiWidget(
                      confettiController: _confetti,
                      blastDirectionality: BlastDirectionality.explosive,
                      emissionFrequency: .1,
                      numberOfParticles: 22,
                      maxBlastForce: 50,
                      minBlastForce: 22,
                      gravity: .22,
                      colors: const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.coral, AppColors.cream],
                    ),
                  ),
                ),
                Positioned.fromRect(
                  rect: sheet.shift(Offset(0, -(1 - fall * fall) * (sheet.bottom + 60) + 12 * hit)),
                  child: Transform.rotate(
                    angle: .035 * give + .02 * hit,
                    alignment: Alignment.topCenter,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        VerdictScroll(width: sheet.width, paper: set.paper, open: open, child: paper!),
                        ..._marks(set),
                      ],
                    ),
                  ),
                ),
                _badge(set, t),
              ],
            );
          },
        ),
      ),
  ];

  /// The dare itself.
  Widget _paper(WheelSet set) {
    final side = VerdictScroll.margin(set.scroll.width);
    return Padding(
      padding: EdgeInsets.fromLTRB(side, set.under + 4, side, 10),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('الحكم على ${_player.name}', style: AppText.big.copyWith(fontSize: 24, color: const Color(0xFFC0352B))),
          ),
          Container(
            margin: const EdgeInsets.only(top: 3, bottom: 4),
            width: 120,
            height: 2.5,
            decoration: BoxDecoration(color: const Color(0x66A8541C), borderRadius: BorderRadius.circular(2)),
          ),
          Expanded(
            child: Center(child: FitText(_dare.text, style: AppText.question.copyWith(fontSize: 29, height: 1.38))),
          ),
        ],
      ),
    );
  }

  /// Done: a seal of red wax. Let off: a stamp, and what it cost.
  List<Widget> _marks(WheelSet set) {
    if (_stage != _Stage.after) return const [];
    final down = _still ? 1.0 : span(_mark.value * 900, WheelSet.press - 130, WheelSet.press), w = set.scroll.width;
    return [
      if (_skipped)
        Positioned.fill(
          child: Align(
            alignment: const Alignment(0, .42),
            child: StampDown(
              down: down,
              angle: -.2,
              child: const InkStamp('انعفى −${PartyNumbers.skipDareCost}', size: 44, paper: Color(0x00FFF1D6)),
            ),
          ),
        )
      else
        PositionedDirectional(
          end: -w * .01,
          bottom: -w * .02,
          child: StampDown(
            down: down,
            angle: .16,
            child: Image.asset(
              GameArt.wheelSeal,
              width: w * .29,
              errorBuilder: (_, _, _) => const Text('✅', style: TextStyle(fontSize: 70)),
            ),
          ),
        ),
    ];
  }

  /// The picture of the dare leaves its slice and lands on the upper rod.
  Widget _badge(WheelSet set, double t) {
    final go = span(t, WheelSet.lifts, WheelSet.lands + 60, Curves.easeInOutCubic), pop = _still ? 0.0 : swing(t, WheelSet.lands + 60, fast: 22, calm: 8);
    // In its slice first, just as the wheel left it.
    final lean = _motion.angleOf(_target, _dares.length), beat = t < WheelSet.lifts ? .13 * sin(t / 900 * 3 * pi).abs() : 0.0;
    final from = set.onWheel(DareWheel.place(lean)), to = Offset(set.scroll.center.dx, set.scroll.top + VerdictScroll.rod(set.scroll.width));
    final size = set.wheel.width / DareWheel.size.width * DareWheel.pictureSize * (1 - go) + set.badge * go;
    final at = Offset.lerp(from, to, go)! - Offset(0, 46 * sin(go * pi));
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: at, width: size, height: size),
      child: Transform.rotate(
        angle: lean + (2 * pi - lean) * go,
        child: Transform.scale(
          scale: 1 + beat + .35 * sin(go * pi) + .16 * pop,
          child: DarePicture(_dare, size: size),
        ),
      ),
    );
  }

  /// What سلّوم says, and the buttons. While he is in the wheel his words come
  /// from there; then he comes out in front of it.
  Widget _bottom(WheelSet set) {
    final inWheel = _stage == _Stage.intro || _stage == _Stage.spinning;
    return Positioned(
      left: 22,
      right: 22,
      bottom: set.bars.bottom + 12,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (inWheel)
            AnimatedBuilder(
              animation: _c,
              builder: (_, child) => Opacity(opacity: _plan == null ? 1 : 1 - span(_t, set.there, set.there + 200), child: child),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: set.bubble),
                child: SpeechBubble(text: _line, fromAbove: true, maxWidth: 400, delay: const Duration(milliseconds: 900)),
              ).animate(delay: 800.ms).fadeIn(duration: 200.ms).scaleXY(begin: .5, alignment: Alignment.topCenter, curve: Curves.easeOutBack),
            )
          else
            HostRow(mood: _mood, line: _line, size: set.host).animate().fadeIn(duration: 250.ms).slideY(begin: .4, curve: Curves.easeOutCubic),
          const SizedBox(height: 10),
          SizedBox(height: 66, child: _buttons()),
        ],
      ),
    );
  }

  Widget? _buttons() => switch (_stage) {
    _Stage.intro => BigButton(
      label: 'لفّ العجلة!',
      color: AppColors.coral,
      height: 60,
      shine: true,
      onPressed: _go,
    ).animate(delay: 700.ms).fadeIn().slideY(begin: .5),
    _Stage.spinning => null,
    _Stage.dare when _free => BigButton(
      label: 'سلمت!',
      icon: Icons.celebration_rounded,
      color: AppColors.gold,
      textColor: AppColors.ink,
      height: 60,
      onPressed: () => _decide(skipped: false),
    ).animate().fadeIn().slideY(begin: .5),
    _Stage.dare => Row(
      children: [
        Expanded(
          child: BigButton(
            label: 'سوّيتها',
            icon: Icons.check_rounded,
            color: AppColors.turquoise,
            textColor: AppColors.ink,
            height: 60,
            onPressed: () => _decide(skipped: false),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: BigButton(
            label: 'أعفيني (−${PartyNumbers.skipDareCost})',
            color: const Color(0xFF5A4B7A),
            height: 60,
            onPressed: () => _decide(skipped: true),
          ),
        ),
      ],
    ).animate().fadeIn().slideY(begin: .5),
    _Stage.after => BigButton(
      label: 'الجولة الجاية',
      icon: Icons.arrow_forward_rounded,
      height: 60,
      onPressed: () => ref.read(gameProvider.notifier).nextRound(),
    ).animate(delay: 350.ms).fadeIn().slideY(begin: .5),
  };
}
