import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';

/// "الجولة 3 / 5" with one dot per round: done rounds get a check, the
/// current one glows gold, the rest wait in purple. Reads right to left.
/// A long party on a narrow phone gets smaller dots.
class RoundProgress extends StatelessWidget {
  const RoundProgress({super.key, required this.current, required this.total, this.allDone = false});

  /// Zero-based index of the round being played.
  final int current;
  final int total;

  /// True on the scoreboard, where the current round is already over.
  final bool allDone;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.nightTop.withValues(alpha: .55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white12, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.gold, width: 1.5),
              ),
              child: Text(
                'الجولة ${current + 1} / $total',
                style: AppText.small.copyWith(color: AppColors.cream, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 10),
            for (var i = 0; i < total; i++) ...[
              if (i > 0) Container(width: total > 6 ? 8 : 14, height: 3, color: i <= current ? AppColors.turquoise.withValues(alpha: .8) : Colors.white24),
              _Dot(state: i < current || (allDone && i == current) ? _S.done : (i == current ? _S.now : _S.next)),
            ],
          ],
        ),
      ),
    );
  }
}

enum _S { done, now, next }

class _Dot extends StatelessWidget {
  const _Dot({required this.state});
  final _S state;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: state == _S.now ? 24 : 20,
      height: state == _S.now ? 24 : 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          _S.done => AppColors.turquoise,
          _S.now => AppColors.gold,
          _S.next => const Color(0xFF4A3270),
        },
        border: Border.all(color: state == _S.next ? Colors.white30 : AppColors.cream, width: 2),
        boxShadow: state == _S.now ? [BoxShadow(color: AppColors.gold.withValues(alpha: .7), blurRadius: 10)] : null,
      ),
      child: state == _S.done ? const Icon(Icons.check_rounded, size: 13, color: AppColors.ink) : null,
    );
    if (state != _S.now) return dot;
    return dot.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.15, duration: 700.ms);
  }
}
