import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/sfx.dart';
import '../../widgets/countdown_ring.dart';

/// Starts, stops and reads a [TimePill].
class TimePillController {
  _TimePillState? _state;

  /// Milliseconds used so far on the current run.
  int get elapsedMs => _state?._elapsed.inMilliseconds ?? 0;
  void stop() => _state?._stop();
}

/// The clock of a challenge. Silent until the last five seconds; pauses while the
/// app is in the background so leaving the game never burns the clock.
class TimePill extends StatefulWidget {
  const TimePill({super.key, required this.controller, required this.seconds, required this.onTimeUp});

  final TimePillController controller;
  final int seconds;
  final VoidCallback onTimeUp;

  @override
  State<TimePill> createState() => _TimePillState();
}

class _TimePillState extends State<TimePill> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  late final AppLifecycleListener _life;
  Duration _elapsed = Duration.zero;
  Duration _base = Duration.zero;
  int _shownLeft = -1;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _ticker.start();
    _life = AppLifecycleListener(onHide: _pause, onShow: _resume);
  }

  void _pause() {
    if (!_ticker.isActive) return;
    _base = _elapsed;
    _ticker.stop();
  }

  void _resume() {
    if (_done || _ticker.isActive) return;
    _ticker.start();
  }

  void _stop() {
    _done = true;
    _base = _elapsed;
    if (_ticker.isActive) _ticker.stop();
  }

  void _onTick(Duration d) {
    _elapsed = _base + d;
    final left = widget.seconds - _elapsed.inSeconds;
    if (left != _shownLeft) {
      setState(() => _shownLeft = left);
      if (left > 0 && left <= 5) {
        Sfx.instance
          ..play(Sound.tickUrgent)
          ..light();
      }
    }
    if (_elapsed.inMilliseconds >= widget.seconds * 1000 && !_done) {
      _stop();
      Sfx.instance
        ..play(Sound.timeup)
        ..heavy();
      widget.onTimeUp();
    }
  }

  @override
  void dispose() {
    widget.controller._state = null;
    _life.dispose();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = (widget.seconds - _elapsed.inSeconds).clamp(0, widget.seconds);
    final urgent = left <= 5;
    // In the last seconds each of them gives it a jolt.
    return TweenAnimationBuilder<double>(
      key: ValueKey(urgent ? left : -1),
      tween: Tween(begin: urgent && left > 0 ? 1.16 : 1, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: ClockFace(left: left / widget.seconds, seconds: left, size: 66, urgent: urgent),
    );
  }
}
