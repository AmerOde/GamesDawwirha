import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';

/// Starts, stops and reads a [TimePill].
class TimePillController {
  _TimePillState? _state;

  /// Milliseconds used so far on the current run.
  int get elapsedMs => _state?._elapsed.inMilliseconds ?? 0;
  void stop() => _state?._stop();
}

/// A "⏱ 01:30" countdown. Silent until the last five seconds; pauses while the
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
    final text = '${(left ~/ 60).toString().padLeft(2, '0')}:${(left % 60).toString().padLeft(2, '0')}';
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      decoration: BoxDecoration(
        color: const Color(0xFF3A1F55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: urgent ? AppColors.coral : AppColors.gold, width: 2.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textDirection: TextDirection.ltr,
            style: AppText.big.copyWith(fontSize: 22, height: 1.2, color: urgent ? AppColors.coral : AppColors.cream),
          ),
          const SizedBox(width: 6),
          Icon(Icons.timer_rounded, color: urgent ? AppColors.coral : AppColors.gold, size: 24),
        ],
      ),
    );
  }
}
