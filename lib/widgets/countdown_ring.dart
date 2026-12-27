import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'pause_scope.dart';

/// Controls a [CountdownRing] from its parent screen.
class CountdownController {
  _CountdownRingState? _state;
  void start() => _state?._start();
  void stop() => _state?._stop();
  int get secondsLeft => _state?._secondsLeft ?? 0;

  /// Time used so far on this run, without the pauses.
  int get elapsedMs => _state?._elapsedMs ?? 0;
}

/// A circular countdown: ticks every second, turns red, shakes and buzzes in
/// the last [urgentFrom] seconds. Stands still under a paused [PauseScope].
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
    widget.controller._state = null;
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final urgent = _secondsLeft <= widget.urgentFrom && _c.isAnimating;
        final color = urgent ? AppColors.coral : AppColors.turquoise;
        // Shake and pulse in the last seconds.
        final elapsed = _c.value * widget.seconds;
        final dx = urgent ? sin(elapsed * 2 * pi * 6) * 3.5 : 0.0;
        final pulse = urgent ? 1 + .08 * (1 - (elapsed % 1)) : 1.0;
        return Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.scale(
            scale: pulse,
            child: SizedBox.square(
              dimension: widget.size,
              child: CustomPaint(
                painter: _RingPainter(1 - _c.value, color),
                child: Center(
                  child: Text(
                    '$_secondsLeft',
                    style: TextStyle(fontFamily: AppFonts.display, fontSize: widget.size * .42, height: 1.3, color: urgent ? AppColors.coral : AppColors.cream),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.left, this.color);
  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    canvas.drawCircle(c, r + 6, Paint()..color = AppColors.nightTop);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withValues(alpha: .12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -pi / 2,
      -2 * pi * left, // drains counter-clockwise
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.left != left || old.color != color;
}
