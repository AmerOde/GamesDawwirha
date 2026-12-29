import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/fill_bar.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';

/// Above a board on which there is more than one thing to find: how many of
/// them there are and have been found, and how many mistakes may still be made.
class BoardBar extends StatelessWidget {
  const BoardBar({super.key, required this.label, required this.found, required this.of, required this.left});
  final String label;
  final int found, of;

  /// Mistakes. At 0 the next one is the last.
  final int left;

  static const high = 37.0;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    // It is one line, and has to stay one.
    maxScaleFactor: 1.12,
    child: _bar(),
  );

  Widget _bar() => Row(
    spacing: 8,
    children: [
      Expanded(
        child: _Plate(
          children: [
            _Word(label),
            Expanded(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: found / of),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (_, full, _) => FillBar(full, color: SlabLook.right.face),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 7),
              child: Text(
                '$found/$of',
                textDirection: TextDirection.ltr,
                style: AppText.big.copyWith(fontSize: 18, height: 1.3, color: AppColors.gold),
              ),
            ),
          ],
        ),
      ),
      _Plate(
        rim: left > 0 ? null : AppColors.coral,
        children: [
          const _Word('غلطات مسموحة'),
          Medal.text(
            '$left',
            size: 26,
            look: left > 0 ? SlabLook.gold : SlabLook.wrong,
          ).animate(key: ValueKey(left)).scale(begin: const Offset(1.5, 1.5), duration: 300.ms, curve: Curves.easeOutBack),
        ],
      ),
    ],
  );
}

class _Plate extends StatelessWidget {
  const _Plate({this.rim, required this.children});
  final Color? rim;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Slab(
    look: SlabLook.night,
    radius: 15,
    depth: 3,
    rim: rim,
    padding: const EdgeInsetsDirectional.fromSTEB(11, 1, 3, 1),
    child: SizedBox(
      height: BoardBar.high - 10,
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 7, children: children),
    ),
  );
}

class _Word extends StatelessWidget {
  const _Word(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.small.copyWith(fontSize: 14.5, height: 1.3, color: AppColors.cream));
}
