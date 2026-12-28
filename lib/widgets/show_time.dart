import 'dart:math';

import 'package:flutter/animation.dart';

/// What the big moments on the stage are timed with. Their clocks run in
/// milliseconds, from the press of the button.

/// How far [t] is on its way from [a] to [b]: 0 to 1.
double span(double t, num a, num b, [Curve curve = Curves.linear]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// The swing of something that got a blow at [at], and calms down.
double swing(double t, num at, {double fast = 27, double calm = 8.5}) {
  final s = (t - at) / 1000;
  return s < 0 || s > .9 ? 0 : exp(-calm * s) * cos(fast * s);
}

/// What is heard and felt in a show, and when. It is told the time once a
/// frame, and lets everything happen once.
class Cues {
  Cues([List<(int, VoidCallback)> cues = const []]) : _cues = [...cues]..sort((a, b) => a.$1.compareTo(b.$1));
  final List<(int, VoidCallback)> _cues;
  int _done = 0;

  void at(double t) {
    while (_done < _cues.length && _cues[_done].$1 <= t) {
      _cues[_done++].$2();
    }
  }

  /// Leaves out what should have come before [t].
  void skipTo(double t) {
    while (_done < _cues.length && _cues[_done].$1 < t) {
      _done++;
    }
  }
}
