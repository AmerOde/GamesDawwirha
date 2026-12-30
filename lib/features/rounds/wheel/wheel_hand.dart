import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/sfx.dart';
import '../../../widgets/pause_scope.dart';
import '../../../widgets/show_time.dart';
import '../../../widgets/wheel_ring.dart';
import 'wheel_set.dart';
import 'wheel_spin.dart';

/// For the [State] of a screen with the big wheel on it: brings the wheel down
/// on the stage, lets a finger turn and flick it, and spins it as planned,
/// with its pegs pushing the pointer along.
mixin WheelHand<T extends StatefulWidget> on State<T>, TickerProviderStateMixin<T>, PausableState<T> {
  int get slices;

  /// Where the wheel's luck comes from.
  Random get luck;

  /// Whether a finger may turn it now.
  bool get loose;

  /// A finger sent it round: [way] is 1 clockwise, -1 the other way.
  void onFlick(int way);

  late final double slice = 2 * pi / slices;

  /// The wheel comes down on the stage.
  late final AnimationController arrival;

  /// From when it is let go, as long as [play] was told.
  late final AnimationController spin;
  late final Ticker _clock = createTicker(_tick);
  var _cues = Cues();

  final motion = WheelMotion();
  final _pointer = WheelPointer();
  SpinPlan? plan;

  /// Nothing moves, as the phone's owner wants it.
  bool still = false;

  /// Where a finger left the wheel. It begins with the pointer on the middle of
  /// a slice, clear of the pegs.
  late double _hand = -slice / 2;

  /// Milliseconds since it was let go.
  double get spun => spin.value * (spin.duration?.inMilliseconds ?? 0);
  double get since => arrival.value * arrival.duration!.inMilliseconds;

  @override
  void initState() {
    super.initState();
    arrival = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
    spin = AnimationController(vsync: this)..addListener(() => _cues.at(spun));
    motion.turned = _hand;
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _arrive() : null);
  }

  void _arrive() {
    still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      motion.lights = WheelLights.landed;
      arrival.value = 1;
      setState(() {});
      return;
    }
    _clock.start();
    arrival.addListener(_thud);
    arrival.forward();
  }

  /// The wheel is on the floor: its lights go on, and سلّوم looks out of it.
  void _thud() {
    if (since < WheelSet.down || motion.lights != WheelLights.off) return;
    Sfx.instance
      ..play(Sound.slam)
      ..heavy();
    setState(() => motion.lights = WheelLights.waiting);
  }

  Duration _last = Duration.zero;
  double _ticked = 0, _tapped = 0;

  /// Once a frame: the wheel goes on, its pegs push the pointer along.
  void _tick(Duration now) {
    final seconds = min((now - _last).inMicroseconds / 1e6, .25);
    _last = now;
    if (seconds <= 0) return;
    final from = motion.turned, to = plan == null ? _hand : plan!.angle(spun);
    final gone = _pointer.follow(from: from, to: to, slice: slice, seconds: seconds);
    motion
      ..clock += seconds
      ..turned = to
      ..speed = plan?.speed(spun) ?? 0
      ..lean = _pointer.lean
      ..show();
    if (gone == 0) return;
    // At full speed there are more pegs than anyone can hear.
    if (motion.clock - _ticked > .055) {
      _ticked = motion.clock;
      Sfx.instance.play(Sound.peg);
    }
    if (motion.clock - _tapped > .09) {
      _tapped = motion.clock;
      Sfx.instance.tap();
    }
  }

  /// How it gets to slice [target] from where it is.
  SpinPlan planTo(int target, {int way = 1, bool flicked = false}) =>
      SpinPlan.draw(slices: slices, target: target, random: luck, from: _hand, way: way, windUp: !flicked);

  /// It is on slice [target] at once, without a spin.
  void jumpTo(SpinPlan plan, int target) => motion
    ..turned = _hand = plan.to
    ..chosen = target
    ..show();

  /// Lets it go. What happens on the way is in [cues], in milliseconds, up to
  /// [all] of them.
  void play(SpinPlan to, {required Cues cues, required int all}) {
    _cues = cues;
    spin.duration = Duration(milliseconds: all);
    plan = to;
    motion.lights = WheelLights.spinning;
    Sfx.instance.medium();
    spin.forward(from: 0);
  }

  // A finger on the wheel -------------------------------------------------
  Offset _finger = Offset.zero;

  /// Makes [child], a wheel so [width], something to turn.
  Widget underHand({required double width, required Widget child}) => GestureDetector(
    onPanStart: loose ? (d) => _finger = d.localPosition : null,
    onPanUpdate: loose ? (d) => _drag(d, width) : null,
    onPanEnd: loose ? (d) => _fling(d, width) : null,
    child: child,
  );

  void _drag(DragUpdateDetails d, double width) {
    final hub = WheelRing.hub * (width / WheelRing.size.width);
    double angle(Offset at) => (at - hub).direction;
    final by = (angle(d.localPosition) - angle(_finger) + pi) % (2 * pi) - pi;
    _finger = d.localPosition;
    // Across the middle there is no telling which way it goes.
    if ((_finger - hub).distance > width * .08) _hand += by;
    if (still) {
      motion
        ..turned = _hand
        ..show();
    }
  }

  void _fling(DragEndDetails d, double width) {
    final arm = _finger - WheelRing.hub * (width / WheelRing.size.width), v = d.velocity.pixelsPerSecond;
    if (arm.distance < 10) return;
    final speed = (arm.dx * v.dy - arm.dy * v.dx) / arm.distanceSquared;
    if (speed.abs() > 2.5) onFlick(speed > 0 ? 1 : -1);
  }

  // ------------------------------------------------------------------------
  @override
  bool get running => spin.isAnimating;
  @override
  void hold() => spin.stop();
  @override
  void release() => spin.forward();

  @override
  void dispose() {
    _clock.dispose();
    arrival.dispose();
    spin.dispose();
    motion.dispose();
    super.dispose();
  }

  /// The wheel on its place in [set]: it falls from over the screen, and gives
  /// when it lands.
  Widget landing(WheelSet set, {required Widget wheel}) => Positioned.fromRect(
    rect: set.wheel,
    child: AnimatedBuilder(
      animation: arrival,
      builder: (_, child) {
        final fall = still ? 1.0 : span(since, 220, WheelSet.down), give = still ? 0.0 : swing(since, WheelSet.down, fast: 24, calm: 7);
        return Transform.translate(
          offset: Offset(0, -(1 - fall * fall) * (set.wheel.bottom + 40)),
          child: Transform.scale(scaleX: 1 + .05 * give, scaleY: 1 - .07 * give, alignment: Alignment.bottomCenter, child: child),
        );
      },
      child: underHand(width: set.wheel.width, child: wheel),
    ),
  );
}
