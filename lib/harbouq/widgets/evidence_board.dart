import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/cork.dart';
import '../../widgets/gold_frame.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/juice.dart';
import '../../widgets/paper.dart';
import '../../widgets/slab.dart';
import '../../widgets/still_paint.dart';

/// A board of cork in a golden frame, with its [title] on a plate at the top.
class CorkBoard extends StatelessWidget {
  const CorkBoard({super.key, required this.title, required this.child});
  final String title;

  /// What is on the cork: it gets all of the room in the frame, and begins
  /// [under] the plate itself.
  final Widget child;

  static const _frame = 9.0;

  /// How far the plate sticks out above the frame, and how far it hangs down
  /// into it.
  static const plate = 22.0, under = 14.0;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      // Large, and only a few things to draw: to keep a picture of it would
      // take longer than it saves.
      CustomPaint(
        painter: const _BoardPainter(),
        child: Padding(padding: const EdgeInsets.fromLTRB(_frame, plate + _frame, _frame, _frame + _BoardPainter.depth), child: child),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Slab(
          look: SlabLook.gold,
          radius: 15,
          depth: 4,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(title, style: AppText.big.copyWith(fontSize: 23, height: 1.45, color: AppColors.ink)),
          ),
        ),
      ),
    ],
  );
}

/// حربوق's board: photos pinned to it, with a red string that goes from one
/// pin to the next.
class EvidenceBoard extends StatelessWidget {
  const EvidenceBoard({super.key, required this.title, required this.count, required this.photo, this.columns = 2});
  final String title;
  final int count, columns;

  /// The photo at a place, a [PinnedPhoto] most of the time.
  final Widget Function(int i) photo;

  static const _side = 13.0, _top = 34.0, _bottom = 20.0, _across = 14.0, _down = 22.0;

  /// How wide a photo is on a board of that size, and where the one at a place
  /// in its row begins. The first one is on the right.
  static double _wide(double board, int columns) => (board - 2 * _side - (columns - 1) * _across) / columns;
  static double _from(int i, double wide, int columns) => _side + (columns - 1 - i % columns) * (wide + _across);

  @override
  Widget build(BuildContext context) => CorkBoard(
    title: title,
    child: LayoutBuilder(
      builder: (context, box) {
        final rows = (count / columns).ceil();
        final wide = _wide(box.maxWidth, columns), high = wide * 1.13;
        Offset at(int i) => Offset(_from(i, wide, columns), _top + i ~/ columns * (high + _down));

        return SizedBox(
          height: _top + rows * high + (rows - 1) * _down + _bottom,
          child: Stack(
            children: [
              for (var i = 0; i < count; i++)
                Positioned(
                  left: at(i).dx,
                  top: at(i).dy,
                  width: wide,
                  height: high,
                  child: photo(i)
                      .animate(delay: (120 + 70 * i).ms)
                      .fadeIn(duration: 140.ms)
                      .scale(begin: const Offset(1.25, 1.25), curve: Curves.easeOutBack, duration: 360.ms),
                ),
              for (var i = 0; i < count; i += columns)
                Positioned(
                  left: 0,
                  right: 0,
                  top: at(i).dy + 7 - _StringPainter.high / 2,
                  height: _StringPainter.high,
                  child: IgnorePointer(
                    child: StillPaint(
                      painter: _StringPainter(first: i, count: min(columns, count - i), columns: columns),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

/// The cork and its frame.
class _BoardPainter extends CustomPainter {
  const _BoardPainter();
  static const depth = 6.0;
  static const _gold = GoldFramePainter(wide: CorkBoard._frame, radius: 26, depth: depth, top: CorkBoard.plate);

  @override
  void paint(Canvas canvas, Size size) {
    _gold.paint(canvas, size);
    final inside = _gold.inside(size);
    canvas
      ..save()
      ..clipRRect(inside);
    Cork.paint(canvas, inside.outerRect);
    // The frame throws its shadow on it.
    canvas
      ..drawRRect(
        inside.shift(const Offset(0, 2)).inflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9
          ..color = const Color(0x38421806),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => false;
}

/// The string over a row of photos, and the pins that hold them.
class _StringPainter extends StillPainter {
  const _StringPainter({required this.first, required this.count, required this.columns});

  /// The first photo of the row, and how many there are in it.
  final int first, count;
  final int columns;

  /// The pins are in the middle of that.
  static const high = 40.0;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = EvidenceBoard._wide(size.width, columns);
    final pins = [for (var i = 0; i < count; i++) Offset(EvidenceBoard._from(i, wide, columns) + wide / 2, high / 2)];
    // In from the side of the frame, over the pins, and out on the other.
    final points = [Offset(size.width, high / 2 - 9), ...pins, const Offset(0, high / 2 - 12)];
    final string = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i], ends = i == 1 || i == points.length - 1;
      string.quadraticBezierTo((a.dx + b.dx) / 2, max(a.dy, b.dy) + (ends ? 5 : 13), b.dx, b.dy);
    }
    Paint pen(Color color, double wide) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas
      ..save()
      ..translate(0, 3)
      ..drawPath(string, pen(const Color(0x47000000), 2.6))
      ..restore()
      ..drawPath(string, pen(const Color(0xFF8E1024), 3.4))
      ..drawPath(string, pen(const Color(0xFFF2465A), 1.7));
    for (final (i, at) in pins.indexed) {
      Pin.paint(canvas, at, Pin.colors[(first + i) % Pin.colors.length]);
    }
  }

  @override
  Object get traits => (first % Pin.colors.length, count, columns);

  @override
  double over(Size size) => 0;
}

/// A photo on thick paper, a little askew: the picture, what it is, and
/// something [below] that.
class PinnedPhoto extends StatelessWidget {
  const PinnedPhoto({
    super.key,
    required this.picture,
    required this.title,
    required this.below,
    this.turn = 0,
    this.stamp,
    this.ink = InkStamp.red,
    required this.onTap,
  });
  final Widget picture, below;
  final String title;

  /// How far it hangs askew, in degrees.
  final double turn;

  /// What is stamped over the picture when it is not to be picked, and in
  /// what [ink].
  final String? stamp;
  final Color ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    onTap: onTap,
    child: StillCard(
      over: 12,
      child: Transform.rotate(
        angle: turn * pi / 180,
        child: Padding(
          // For its shadow.
          padding: const EdgeInsets.only(bottom: 5),
          child: StillPaint(
            painter: const PaperPainter(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
              child: Column(
                children: [
                  Expanded(
                    child: DecoratedBox(
                      position: DecorationPosition.foreground,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Slab.ink, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            picture,
                            if (stamp case final stamp?) ...[
                              const ColoredBox(color: Color(0xA8FFF6E0)),
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Transform.rotate(angle: -.16, child: InkStamp(stamp, size: 32, ink: ink)),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 28,
                    child: FittedBox(
                      child: Text(title, style: AppText.big.copyWith(fontSize: 21, height: 1.3, color: AppColors.ink)),
                    ),
                  ),
                  SizedBox(height: 18, child: FittedBox(child: below)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
