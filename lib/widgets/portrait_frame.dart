import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'slab.dart';

/// A frame around a portrait. They are earned in عالم حربوق; whoever plays a
/// سهرة on this phone may wear them.
enum PortraitFrame {
  copper('إطار النحاس'),
  sadu('إطار السدو'),
  turquoise('إطار الفيروز'),
  stars('إطار ليلة النجوم'),
  crown('إطار التاج'),
  masked('إطار الملثّم');

  const PortraitFrame(this.title);
  final String title;

  /// A portrait is known by its file. One with a frame has the name of that
  /// after it: «avatar_05.webp#sadu».
  static const _sign = '#';

  /// [avatar] without the frame that is written behind it, and that frame.
  static (String, PortraitFrame?) split(String avatar) {
    final at = avatar.indexOf(_sign);
    return at < 0 ? (avatar, null) : (avatar.substring(0, at), values.asNameMap()[avatar.substring(at + 1)]);
  }

  /// [avatar] in this frame, or in none.
  static String put(String avatar, PortraitFrame? frame) => split(avatar).$1 + (frame == null ? '' : '$_sign${frame.name}');

  /// How much of the radius of the portrait it takes.
  static const _wide = .2;

  /// Paints it as the edge of a disc.
  void paint(Canvas canvas, Offset at, double r) {
    final w = max(3.5, r * _wide), mid = r - w / 2;
    Paint fill(Color c) => Paint()..color = c;
    Paint line(Color c, double wide) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = wide;
    void ring(List<Color> colors) => canvas.drawCircle(
      at,
      mid,
      line(Colors.white, w)
        ..shader = SweepGradient(
          transform: const GradientRotation(-pi / 2),
          colors: [...colors, colors.first],
        ).createShader(Rect.fromCircle(center: at, radius: r)),
    );
    void edges(Color c) => canvas
      ..drawCircle(at, r - w * .07, line(c, w * .16))
      ..drawCircle(at, r - w * .95, line(c, w * .16));
    Offset on(double angle, [double? far]) => at + Offset(cos(angle), sin(angle)) * (far ?? mid);
    void around(int count, void Function(double angle, int i) draw) {
      for (var i = 0; i < count; i++) {
        draw(-pi / 2 + 2 * pi * i / count, i);
      }
    }

    // On a face as small as that nothing of it could be made out but its colors.
    final small = r < 14;
    switch (this) {
      case copper:
        ring(const [Color(0xFFFFD2A1), Color(0xFFC4702E), Color(0xFFF2A765), Color(0xFF8F4517), Color(0xFFF2A765), Color(0xFFC4702E)]);
        if (small) return;
        edges(const Color(0xFF6E3210));
        around(8, (a, _) {
          canvas
            ..drawCircle(on(a), w * .27, fill(const Color(0xFF6E3210)))
            ..drawCircle(on(a) - Offset(w * .06, w * .08), w * .19, fill(const Color(0xFFFFDDB5)));
        });
      case sadu:
        canvas.drawCircle(at, mid, line(const Color(0xFFA81E32), w));
        if (small) return;
        final step = 2 * pi / 18;
        around(18, (a, i) {
          Path tooth(double base, double tip, double half) => Path()..addPolygon([on(a - step * half, base), on(a + step * half, base), on(a, tip)], true);
          canvas
            ..drawPath(tooth(r - w * .92, r - w * .32, .5), fill(const Color(0xFFFFF3D6)))
            ..drawPath(tooth(r - w * .92, r - w * .58, .26), fill(const Color(0xFF1C1210)));
        });
        edges(const Color(0xFF1C1210));
      case turquoise:
        ring(const [Color(0xFFFFE79A), Color(0xFFE09A20), Color(0xFFFFD75E), Color(0xFFB06D0C), Color(0xFFFFD75E), Color(0xFFE09A20)]);
        if (small) return;
        edges(const Color(0xFF7A4706));
        around(12, (a, _) {
          canvas
            ..drawCircle(on(a), w * .34, fill(const Color(0xFF0B5F6C)))
            ..drawCircle(on(a), w * .27, fill(const Color(0xFF25C9C3)))
            ..drawCircle(on(a) - Offset(w * .08, w * .1), w * .09, fill(Colors.white));
        });
      case stars:
        ring(const [Color(0xFF3C4FC0), Color(0xFF1A1E63), Color(0xFF3C4FC0), Color(0xFF12144A)]);
        if (small) return;
        edges(AppColors.gold);
        around(10, (a, i) {
          if (i.isEven) {
            canvas.drawPath(_star(on(a), w * .37), fill(const Color(0xFFFFE08A)));
          } else {
            canvas.drawCircle(on(a), w * .1, fill(Colors.white));
          }
        });
      case crown:
        ring(const [Color(0xFFFFF1B8), Color(0xFFF0A71E), Color(0xFFFFE07A), Color(0xFFC97C0A), Color(0xFFFFE07A), Color(0xFFF0A71E)]);
        if (small) return;
        edges(const Color(0xFF8A4E05));
        _crown(canvas, on(-pi / 2, r + w * .12), w * 1.55);
      case masked:
        canvas.drawCircle(at, mid, line(const Color(0xFFF3ECFF), w));
        final count = small ? 14 : 28, step = 2 * pi / count;
        around(count, (a, i) {
          final far = i.isEven ? r - w * .28 : r - w * .72;
          canvas.drawArc(Rect.fromCircle(center: at, radius: far), a, step, false, line(const Color(0xFF6A35B8), w * .44));
        });
        if (small) return;
        edges(const Color(0xFF35156B));
        // His agal, over the top.
        for (final far in [r - w * .2, r - w * .68]) {
          canvas.drawArc(
            Rect.fromCircle(center: at, radius: far),
            -pi / 2 - .62,
            1.24,
            false,
            line(const Color(0xFF14101E), w * .34)..strokeCap = StrokeCap.round,
          );
        }
    }
  }

  static Path _star(Offset at, double r) =>
      Path()..addPolygon([for (var i = 0; i < 10; i++) at + Offset(cos(-pi / 2 + pi * i / 5), sin(-pi / 2 + pi * i / 5)) * (i.isEven ? r : r * .46)], true);

  /// A small crown that stands on [foot], [wide] to each side.
  static void _crown(Canvas canvas, Offset foot, double wide) {
    final high = wide * 1.05;
    Offset p(double x, double y) => foot + Offset(x * wide, -y * high);
    final shape = Path()..addPolygon([p(-.82, -.25), p(-1, .72), p(-.46, .34), p(0, 1), p(.46, .34), p(1, .72), p(.82, -.25)], true);
    canvas
      ..drawPath(
        shape,
        Paint()
          ..color = Slab.ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = wide * .3,
      )
      ..drawPath(
        shape,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF0A8), Color(0xFFF2A51C)],
          ).createShader(shape.getBounds()),
      );
    for (final (at, color) in [(p(-1, .76), const Color(0xFF25C9C3)), (p(0, 1.02), const Color(0xFFFF4F6D)), (p(1, .76), const Color(0xFF25C9C3))]) {
      canvas
        ..drawCircle(at, wide * .2, Paint()..color = Slab.ink)
        ..drawCircle(at, wide * .14, Paint()..color = color);
    }
  }
}
