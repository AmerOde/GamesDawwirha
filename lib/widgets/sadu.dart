import 'dart:ui';

/// The weave of the tents and the cushions of the Gulf, for the bands and the
/// edges of cards. Each piece of it is one shape, however many threads it has:
/// it costs as much to draw as a single one of them.
abstract final class Sadu {
  /// Rows of diamonds, one in the other, all over [box].
  static void field(Canvas canvas, Rect box, Color color, {double step = 30}) {
    final weave = Path()..fillType = PathFillType.evenOdd;
    final half = step / 2, across = (box.width / step).ceil(), left = box.center.dx - across / 2 * step;
    var odd = false;
    for (var y = box.top; y < box.bottom + half; y += half, odd = !odd) {
      for (var i = 0; i <= across; i++) {
        final at = Offset(left + i * step + (odd ? half : 0), y);
        for (final r in const [.44, .3, .15]) {
          _diamond(weave, at, step * r, step * r);
        }
      }
    }
    canvas.drawPath(weave, Paint()..color = color);
  }

  /// A woven strip along [box], in [thread] on whatever is under it: diamonds
  /// in a row, and teeth between them on both edges.
  static void strip(Canvas canvas, Rect box, Color thread) {
    final h = box.height, n = (box.width / (h * 1.25)).round().clamp(1, 400), step = box.width / n;
    final weave = Path()..fillType = PathFillType.evenOdd;
    for (var i = 0; i < n; i++) {
      final x = box.left + (i + .5) * step, tooth = step * .3;
      _diamond(weave, Offset(x, box.center.dy), step * .36, h * .36);
      _diamond(weave, Offset(x, box.center.dy), step * .16, h * .16);
      for (final (y, way) in [(box.top, 1), (box.bottom, -1)]) {
        final at = x + step / 2;
        if (i < n - 1) {
          weave
            ..moveTo(at - tooth, y)
            ..lineTo(at + tooth, y)
            ..lineTo(at, y + way * h * .38)
            ..close();
        }
      }
    }
    canvas.drawPath(weave, Paint()..color = thread);
  }

  static void _diamond(Path to, Offset at, double wide, double high) => to
    ..moveTo(at.dx, at.dy - high)
    ..lineTo(at.dx + wide, at.dy)
    ..lineTo(at.dx, at.dy + high)
    ..lineTo(at.dx - wide, at.dy)
    ..close();
}
