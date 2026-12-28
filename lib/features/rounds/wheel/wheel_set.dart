import 'dart:math';

import 'package:flutter/material.dart';

import '../../../widgets/background_theme.dart';
import '../../../widgets/show_time.dart';
import '../../../widgets/stage_lights.dart';
import 'dare_wheel.dart';
import 'verdict_scroll.dart';

/// Where everything is on a screen of [size], and when, once the wheel has
/// stopped at [there].
class WheelSet {
  WheelSet(this.size, this.bars, {required this.host, required this.there});
  final Size size;
  final EdgeInsets bars;

  /// How big سلّوم is.
  final double host;
  final int there;

  /// Milliseconds: when the wheel comes down on the stage.
  static const down = 640;

  /// Milliseconds after the wheel has stopped: the picture leaves its slice,
  /// the scroll falls, lands and opens.
  static const lifts = 900, falls = 960, lands = 1300, opens = 1380, over = 2100;

  /// How long the seal takes to come down.
  static const press = 190;

  /// The buttons and what is under them.
  double get _floor => bars.bottom + 12 + 66 + 10;

  /// It stands on the podium, as big as it can be with room for a name above it.
  late final wheel = () {
    final foot = min(GameScene.stage.on(size, .5, .796).dy, size.height - _floor - 58);
    final w = min(min(size.width - 18, 460.0), (foot - bars.top - 134) / DareWheel.aspect);
    return Rect.fromLTWH((size.width - w) / 2, foot - w * DareWheel.aspect, w, w * DareWheel.aspect);
  }();

  /// Where a place on the wheel is on the screen.
  Offset onWheel(Offset at) => wheel.topLeft + at * (wheel.width / DareWheel.size.width);
  late final hub = onWheel(DareWheel.hub);

  /// How high his words may be, over the foot of the wheel at the most.
  double get bubble => size.height - _floor - wheel.bottom + 26;

  /// The picture on the scroll, and how far down the paper it reaches.
  double get badge => scroll.width * .33;
  double get under => badge / 2 + VerdictScroll.rod(scroll.width) - VerdictScroll.sheet(scroll.width);

  /// The room for the scroll, with its picture on top.
  late final _wide = min(size.width - 16, 440.0), _shut = VerdictScroll.shut(_wide);
  late final _over = bars.top + 60 + _wide * .165 - VerdictScroll.rod(_wide), _high = size.height - _floor - host - 14 - _over;

  /// How long its paper is.
  late final paper = min(_high - _shut, _wide * .80);
  late final scroll = Rect.fromLTWH((size.width - _wide) / 2, _over + (_high - _shut - paper) / 2, _wide, _shut + paper);

  /// The whole stage jumps when the wheel lands on it: [give] is 1 at the blow,
  /// and swings to 0.
  Matrix4 jolt(double give) {
    final k = 1 + 14 * give.abs() / size.height;
    return Matrix4.identity()
      ..translateByDouble(size.width / 2, size.height / 2 + 7 * give, 0, 1)
      ..scaleByDouble(k, k, 1, 1)
      ..translateByDouble(-size.width / 2, -size.height / 2, 0, 1);
  }

  /// The camera goes up to the pointer while the wheel slows down, and back
  /// when the scroll comes.
  Matrix4 camera(double t) {
    final near = there == 0 ? 0.0 : span(t, 1700, 4100, Curves.easeInOutCubic) * (1 - span(t, there + falls - 60, there + lands + 60, Curves.easeInOutCubic));
    if (near == 0) return Matrix4.identity();
    const much = .46;
    // It gets a push when the wheel stops.
    final on = onWheel(DareWheel.tip), k = 1 + much * near + (t < there ? 0 : .07 * (1 - span(t, there, there + 420, Curves.easeOutCubic)));
    // As far down as it goes with no edge of the stage in sight.
    final to = on + Offset(size.width / 2 - on.dx, (size.height * .42 - on.dy).clamp(-much * (size.height - on.dy), much * on.dy)) * near;
    return Matrix4.identity()
      ..translateByDouble(to.dx, to.dy, 0, 1)
      ..scaleByDouble(k, k, 1, 1)
      ..translateByDouble(-on.dx, -on.dy, 0, 1);
  }
}

/// The shadow under the wheel while it comes down.
class WheelFloor extends CustomPainter {
  WheelFloor(this.set, this.arrival) : super(repaint: arrival);
  final WheelSet set;
  final AnimationController arrival;

  @override
  void paint(Canvas canvas, Size size) {
    final t = arrival.value * arrival.duration!.inMilliseconds, near = span(t, 220, WheelSet.down, Curves.easeIn);
    final foot = set.wheel.bottomCenter, r = set.wheel.width * (.76 - .21 * near), shade = Rect.fromCircle(center: Offset.zero, radius: r);
    // A round shadow, seen from the side.
    canvas
      ..save()
      ..translate(foot.dx, foot.dy - 5)
      ..scale(1, .09)
      ..drawCircle(
        Offset.zero,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.black.withValues(alpha: .7 * near),
              Colors.black.withValues(alpha: .6 * near),
              Colors.transparent,
            ],
            stops: const [0, .78, 1],
          ).createShader(shade),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(WheelFloor old) => old.set.size != set.size;
}

/// The dust it raises when it lands, in front of its feet.
class WheelDust extends CustomPainter {
  WheelDust(this.set, this.arrival) : super(repaint: arrival);
  final WheelSet set;
  final AnimationController arrival;

  @override
  void paint(Canvas canvas, Size size) {
    final t = arrival.value * arrival.duration!.inMilliseconds;
    paintDust(canvas, set.wheel.bottomCenter, set.wheel.width * .62, span(t, WheelSet.down, WheelSet.down + 700));
  }

  @override
  bool shouldRepaint(WheelDust old) => old.set.size != set.size;
}
