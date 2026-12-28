import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

/// One go at the wheel. Where it stops is drawn first; this is how it gets
/// there: a small pull back, then six turns or so, slower and slower, and at
/// the end it rolls back a hair.
///
/// Angles are in radians, clockwise. At 0 the first slice begins at the
/// pointer and the others follow it clockwise.
@immutable
class SpinPlan {
  const SpinPlan({required this.from, required this.to, this.windUp = true});

  /// Stops on slice [target] of [slices], and never so close to its edge that
  /// anyone could argue. [way] is 1 clockwise and -1 the other way round.
  factory SpinPlan.draw({required int slices, required int target, required Random random, double from = 0, int way = 1, bool windUp = true}) {
    final stop = -(target + .5 + (random.nextDouble() - .5) * .6) * 2 * pi / slices;
    final far = from + way * 2 * pi * (5 + random.nextDouble());
    // On from there to the first time that slice comes by.
    return SpinPlan(from: from, to: far + way * (way * (stop - far) % (2 * pi)), windUp: windUp);
  }

  final double from;
  final double to;

  /// Whether it is pulled back first. A finger that flicks it already did that.
  final bool windUp;

  /// The slice at the pointer when the wheel is turned to [angle].
  static int under(double angle, int slices) => (-angle / (2 * pi / slices) % slices).floor() % slices;

  static const _pull = .24, _past = .03;

  /// Milliseconds: when it is let go, when it is there, and when it is still.
  int get off => windUp ? 340 : 0;
  int get there => off + 4500;
  int get still => there + 260;

  double angle(double ms) {
    final way = (to - from).sign, back = windUp ? _pull : 0.0;
    if (ms < off) return from - way * back * Curves.easeInOutSine.transform(ms / off);
    final first = from - way * back, last = to + way * _past;
    if (ms < there) return first + (last - first) * (1 - pow(1 - (ms - off) / (there - off), 2.4));
    return last - way * _past * Curves.easeInOutSine.transform(((ms - there) / (still - there)).clamp(0, 1));
  }

  /// How fast it turns then, in radians a second. Not measured from one frame
  /// to the next: a frame that comes late would make it jump.
  double speed(double ms) => (angle(ms + 2) - angle(ms)) * 500;
}

/// The pointer over the pegs between the slices. Each peg pushes it along and
/// lets go of it, and it swings back.
class WheelPointer {
  /// How far it leans, in radians: above 0 its tip is to the right.
  double get lean => _lean;
  double _lean = 0, _speed = 0;

  /// The way the wheel went last.
  int _way = 1;

  /// A peg touches the pointer this far before the top, and slips off it this
  /// far after.
  static const touches = .065, slips = .05;

  /// Of the wheel, in the units of its picture: how far out the pegs are, how
  /// thick a peg and the tip are together, and from where the pointer hangs
  /// down to them.
  static const _pegs = 352.0, _thick = 23.0, _arm = 79.0;

  /// The wheel, with a peg after every [slice], went on from one angle to
  /// another in [seconds]. Says how many pegs got past.
  int follow({required double from, required double to, required double slice, required double seconds}) {
    if (to != from) _way = to > from ? 1 : -1;
    // In small steps: at full speed there is a new peg nearly every frame.
    final steps = max((to - from).abs() / .02, seconds / .004).ceil().clamp(1, 400), dt = min(seconds, .1) / steps;
    for (var i = 1; i <= steps; i++) {
      _speed += (-1400 * _lean - 13 * _speed) * dt;
      _lean += _speed * dt;
      // The peg at the top: a little past it, or not there yet.
      final past = _way * (from + (to - from) * i / steps) % slice, peg = past <= slips ? past : past - slice;
      if (peg < -touches) continue;
      final push = asin(((_pegs * sin(peg) + _thick) / _arm).clamp(-1, 1));
      if (_way * _lean < push) {
        _lean = _way * push;
        _speed = 0;
      }
    }
    int gone(double angle) => ((_way * angle - slips) / slice).floor();
    return gone(to) - gone(from);
  }
}
