import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'fit.dart';
import 'medal.dart';
import 'slab.dart';

/// How an answer stands.
enum AnswerState {
  /// The question is not out yet: only its place is there, with the light off.
  waiting,

  /// Can be picked.
  open,

  /// Was picked, and nobody knows yet whether it is right.
  picked,
  right,
  wrong,

  /// Neither right nor picked.
  passed,
}

/// An answer to press: a thick piece with its letter on a coin. When the right
/// one is known, the coin turns into the sign for that.
class AnswerSlab extends StatefulWidget {
  const AnswerSlab({super.key, this.text = '', this.picture, this.place, this.state = AnswerState.open, this.onTap, this.size = 24});
  final String text;

  /// In place of [text].
  final Widget? picture;

  /// Which of the answers it is: 0 for أ. Without one there is no letter, only
  /// the sign for right or wrong.
  final int? place;
  final AnswerState state;
  final VoidCallback? onTap;

  /// How big its letters are, where there is room for that.
  final double size;

  static const letters = ['أ', 'ب', 'ج', 'د', 'هـ', 'و'];

  @override
  State<AnswerSlab> createState() => _AnswerSlabState();
}

class _AnswerSlabState extends State<AnswerSlab> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  /// How big the coin is, and how far it sticks out above and at the side.
  static const _coin = 34.0, _out = 10.0;

  @override
  void didUpdateWidget(AnswerSlab old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state && (widget.state == AnswerState.right || widget.state == AnswerState.wrong)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnswerSlab(:text, :picture, :place, :state, :onTap, :size) = widget;
    final look = switch (state) {
      AnswerState.open => SlabLook.violet,
      AnswerState.picked => SlabLook.gold,
      AnswerState.right => SlabLook.right,
      AnswerState.wrong => SlabLook.wrong,
      AnswerState.waiting || AnswerState.passed => SlabLook.off,
    };
    final letter = place == null ? null : AnswerSlab.letters[place % AnswerSlab.letters.length];
    final coin = switch (state) {
      AnswerState.right => Medal.icon(Icons.check_rounded, key: const ValueKey('right'), size: _coin + 2, look: SlabLook.right),
      AnswerState.wrong => Medal.icon(Icons.close_rounded, key: const ValueKey('wrong'), size: _coin + 2, look: SlabLook.wrong),
      _ when letter == null => const SizedBox(key: ValueKey('none')),
      AnswerState.open => Medal.text(letter, key: const ValueKey('letter'), size: _coin),
      AnswerState.picked => Medal.text(letter, key: const ValueKey('picked'), size: _coin + 2, look: SlabLook.violet),
      _ => Medal.text(letter, key: const ValueKey('off'), size: _coin, look: SlabLook.off),
    };
    final tile = Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        PressSlab(
          look: look,
          quiet: true,
          onTap: state == AnswerState.open ? onTap : null,
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: picture != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Center(child: picture),
                )
              : CustomSingleChildLayout(
                  delegate: letter == null ? const _Beside(8, 8) : const _Beside(_coin + 2 - _out + 1, 12),
                  child: state == AnswerState.waiting
                      ? null
                      : AnswerText(
                          text,
                          style: AppText.button.copyWith(fontSize: size, color: look.text),
                        ),
                ),
        ),
        PositionedDirectional(
          top: -_out,
          start: -_out,
          child: IgnorePointer(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
              child: coin,
            ),
          ),
        ),
      ],
    );
    // The right one jumps for joy, the wrong one shakes its head.
    return AnimatedBuilder(
      animation: _c,
      child: tile,
      builder: (_, child) {
        final t = _c.value;
        return switch (state) {
          AnswerState.right => Transform.scale(scale: 1 + .08 * sin(pi * t), child: child),
          _ => Transform.translate(offset: Offset(9 * sin(6 * pi * t) * (1 - t), 0), child: child),
        };
      },
    );
  }
}

/// In the middle of the button, but never under the coin: what is too wide for
/// that uses the room at the other side.
class _Beside extends SingleChildLayoutDelegate {
  const _Beside(this.coin, this.free);

  /// How much is taken at the side of the coin, and how much stays free at the
  /// other.
  final double coin, free;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints room) => BoxConstraints.loose(Size(max(0, room.maxWidth - coin - free), room.maxHeight));

  // The game is read from right to left: the coin is on the right.
  @override
  Offset getPositionForChild(Size size, Size child) =>
      Offset(min((size.width - child.width) / 2, size.width - coin - child.width), (size.height - child.height) / 2);

  @override
  bool shouldRelayout(_Beside old) => old.coin != coin || old.free != free;
}

/// The answers two by two. The rows share whatever height there is, so that a
/// short phone never clips the last one.
class AnswerGrid extends StatelessWidget {
  const AnswerGrid({super.key, required this.count, required this.slab, this.high = 74, this.gap = 16});
  final int count;

  /// The answer at a place, an [AnswerSlab].
  final Widget Function(int i) slab;

  /// How high a row is at the most, and how much is free between two.
  final double high, gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final rows = (count / 2).ceil(), all = room.maxHeight.isFinite ? (room.maxHeight - gap * (rows - 1)) / rows : high;
      return Column(
        mainAxisSize: room.maxHeight.isFinite ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: gap,
        children: [
          for (var r = 0; r < count; r += 2)
            SizedBox(
              height: min(all, high),
              child: Row(spacing: 14, children: [for (var i = r; i < min(r + 2, count); i++) Expanded(child: slab(i))]),
            ),
        ],
      );
    },
  );
}

/// An answer on its button. A long one takes two lines, where that keeps its
/// letters bigger.
class AnswerText extends StatelessWidget {
  const AnswerText(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FitText(text, style: style.copyWith(height: 1.2), line: .84);
}
