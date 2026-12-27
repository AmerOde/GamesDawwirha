import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/numbers.dart';

/// How one challenge went.
@immutable
class ChallengeOutcome {
  const ChallengeOutcome({required this.correct, required this.ms, required this.limitMs, this.hints = 0});

  final bool correct;

  /// Time taken, and the time that was allowed (0 = untimed).
  final int ms;
  final int limitMs;
  final int hints;

  /// 100 for a right answer, up to 50 more for speed, 25 less per hint (never
  /// below 40). A wrong answer scores nothing.
  int get score {
    if (!correct) return 0;
    const most = HarbouqNumbers.speedPoints;
    final speed = limitMs <= 0 ? most ~/ 2 : (most * (1 - ms / limitMs)).clamp(0, most).round();
    return max(HarbouqNumbers.leastPoints, HarbouqNumbers.points + speed - HarbouqNumbers.hintCost * hints);
  }

  /// Answered right in the first third of the time, with no hint.
  bool get fast => correct && hints == 0 && limitMs > 0 && ms < limitMs / 3;
}

/// A finished level: the outcomes and what they are worth.
@immutable
class LevelResult {
  const LevelResult(this.outcomes);

  /// A level that ended early (out of lives): the challenges never reached
  /// count as wrong, so stars still reflect the whole level.
  factory LevelResult.cutShort(List<ChallengeOutcome> played, int total, int limitMs) =>
      LevelResult([...played, for (var i = played.length; i < total; i++) ChallengeOutcome(correct: false, ms: 0, limitMs: limitMs)]);

  final List<ChallengeOutcome> outcomes;

  int get score => outcomes.fold(0, (a, o) => a + o.score);
  int get maxScore => outcomes.length * (HarbouqNumbers.points + HarbouqNumbers.speedPoints);
  int get correct => outcomes.where((o) => o.correct).length;
  int get wrong => outcomes.length - correct;
  int get hints => outcomes.fold(0, (a, o) => a + o.hints);
  int get ms => outcomes.fold(0, (a, o) => a + o.ms);

  /// Share of right answers, 0–1.
  double get accuracy => outcomes.isEmpty ? 0 : correct / outcomes.length;

  /// No star under half right; then 1–3 by score.
  int get stars {
    if (outcomes.isEmpty || accuracy < HarbouqNumbers.passShare) return 0;
    final r = score / maxScore;
    if (r >= HarbouqNumbers.threeStarsShare) return 3;
    if (r >= HarbouqNumbers.twoStarsShare) return 2;
    return 1;
  }

  bool get passed => stars > 0;
}
