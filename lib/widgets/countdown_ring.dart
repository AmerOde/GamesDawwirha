import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'medal.dart';
import 'pause_scope.dart';
import 'slab.dart';
import 'still_paint.dart';

/// Controls a [CountdownRing] from its parent screen.
class CountdownController {
  _CountdownRingState? _state;
  void start() => _state?._start();
  void stop() => _state?._stop();
  bool get running => _state?.running ?? false;
  int get secondsLeft => _state?._secondsLeft ?? 0;

  /// Time used so far on this run, without the pauses.
  int get elapsedMs => _state?._elapsedMs ?? 0;
}

/// A clock in a golden case that runs out: ticks every second, turns red,
/// shakes and buzzes in the last [urgentFrom] seconds. Stands still under a
/// paused [PauseScope].
class CountdownRing extends StatefulWidget {
  const CountdownRing({super.key, required this.controller, required this.seconds, required this.onTimeUp, this.urgentFrom = 5, this.size = 92, this.onSecond});

  final CountdownController controller;
  final int seconds;
  final int urgentFrom;
  final VoidCallback onTimeUp;
  final double size;

  /// Told the seconds left each time the number changes.
  final ValueChanged<int>? onSecond;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing> with SingleTickerProviderStateMixin, PausableState {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  );
  late int _secondsLeft = widget.seconds;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _c.addListener(_onTick);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        Sfx.instance
          ..play(Sound.timeup)
          ..heavy();
        widget.onTimeUp();
      }
    });
  }

  void _start() => _c.forward(from: 0);
  void _stop() => _c.stop();
  int get _elapsedMs => (_c.value * widget.seconds * 1000).round();

  @override
  bool get running => _c.isAnimating;
  @override
  void hold() => _c.stop();
  @override
  void release() => _c.forward();

  void _onTick() {
    final left = (widget.seconds * (1 - _c.value)).ceil();
    if (left != _secondsLeft) {
      setState(() => _secondsLeft = left);
      widget.onSecond?.call(left);
      if (left > 0) {
        if (left <= widget.urgentFrom) {
          Sfx.instance
            ..play(Sound.tickUrgent)
            ..light();
        } else {
          Sfx.instance.play(Sound.tick);
        }
      }
    }
  }

  @override
  void dispose() {
    // One that is on its way out must not take the clock away from the next.
    if (widget.controller._state == this) widget.controller._state = null;
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final urgent = _secondsLeft <= widget.urgentFrom && _c.isAnimating;
          // Shake and pulse in the last seconds.
          final elapsed = _c.value * widget.seconds;
          final dx = urgent ? sin(elapsed * 2 * pi * 6) * 3.5 : 0.0;
          final pulse = urgent ? 1 + .08 * (1 - (elapsed % 1)) : 1.0;
          return Transform.translate(
            offset: Offset(dx, 0),
            child: Transform.scale(
              scale: pulse,
              child: ClockFace(left: 1 - _c.value, seconds: _secondsLeft, size: widget.size, urgent: urgent),
            ),
          );
        },
      ),
    );
  }
}

/// The clock itself, with [seconds] on it: [left] of its light is still on.
class ClockFace extends StatelessWidget {
  const ClockFace({super.key, required this.left, required this.seconds, required this.size, this.urgent = false});
  final double left, size;
  final int seconds;
  final bool urgent;

  static const _calm = SlabLook(light: Color(0xFF3B2470), face: Color(0xFF1D1040), side: Color(0xFF0E0624));
  static const _alarm = SlabLook(light: Color(0xFF8E2A44), face: Color(0xFF4E1029), side: Color(0xFF2A0615));

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: MedalPainter(look: SlabLook.gold, core: urgent ? _alarm : _calm, ring: size * .075),
    child: CustomPaint(
      foregroundPainter: _LightPainter(
        left,
        urgent
            ? AppColors.coral
            : left < .5
            ? AppColors.gold
            : AppColors.turquoise,
      ),
      child: SizedBox.square(
        dimension: size,
        child: Center(
          child: Text(
            '$seconds',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppFonts.display,
              fontSize: size * (seconds > 99 ? .29 : .39),
              height: 1.3,
              color: urgent ? const Color(0xFFFFC9CC) : AppColors.cream,
              shadows: const [Shadow(color: Color(0xFF0B0420), offset: Offset(0, 2))],
            ),
          ),
        ),
      ),
    ),
  );
}

class _LightPainter extends CustomPainter {
  _LightPainter(this.left, this.color);
  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, c = size.center(Offset(0, -s * .03)), r = s * .315, wide = s * .078;
    final box = Rect.fromCircle(center: c, radius: r);
    Paint pen(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, pen(const Color(0xFF0B0420), wide));
    if (left <= 0) return;
    // It drains counter-clockwise.
    final sweep = -2 * pi * left, end = -pi / 2 + sweep;
    canvas
      ..drawArc(box, -pi / 2, sweep, false, pen(color, wide * .82))
      ..drawArc(box, -pi / 2, sweep, false, pen(Color.lerp(color, Colors.white, .55)!, wide * .26))
      ..drawCircle(c + Offset(cos(end), sin(end)) * r, wide * .62, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.left != left || old.color != color;
}
