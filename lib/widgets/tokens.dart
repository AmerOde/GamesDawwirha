import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'slab.dart';

/// What can be won or lost, and is counted in rows of thick pieces.
enum Token {
  star(SlabLook(light: Color(0xFFFFF3B4), face: Color(0xFFFFC83D), side: Color(0xFFA85A06))),
  heart(SlabLook(light: Color(0xFFFF9AA2), face: Color(0xFFF23B50), side: Color(0xFF8A1028)));

  const Token(this.look);
  final SlabLook look;

  /// Its shape in a circle of 1 around the origin.
  Path get shape => switch (this) {
    star => _star,
    heart => _heart,
  };

  static final _star = () {
    Offset at(int i) => Offset.fromDirection(-pi / 2 + i * pi / 5, i.isEven ? 1 : .56);
    final path = Path();
    for (var i = 0; i < 10; i++) {
      // It turns before each corner: more so at the points.
      final corner = at(i), t = i.isEven ? .3 : .16;
      final from = Offset.lerp(corner, at(i - 1), t)!, to = Offset.lerp(corner, at(i + 1), t)!;
      i == 0 ? path.moveTo(from.dx, from.dy) : path.lineTo(from.dx, from.dy);
      path.quadraticBezierTo(corner.dx, corner.dy, to.dx, to.dy);
    }
    return path..close();
  }();

  static final _heart = Path()
    ..moveTo(0, .92)
    ..cubicTo(-.3, .64, -1, .22, -1, -.3)
    ..cubicTo(-1, -.7, -.72, -.9, -.48, -.9)
    ..cubicTo(-.24, -.9, -.08, -.76, 0, -.56)
    ..cubicTo(.08, -.76, .24, -.9, .48, -.9)
    ..cubicTo(.72, -.9, 1, -.7, 1, -.3)
    ..cubicTo(1, .22, .3, .64, 0, .92)
    ..close();
}

/// Stars or hearts in a row, thick like the coins and buttons here: those that
/// are there shine, the places of the others are dark. Sharp at any size.
class TokenRow extends StatelessWidget {
  const TokenRow(this.token, this.count, {super.key, this.of = 3, this.size = 20, this.gap = 2, this.arch = 0});

  const TokenRow.star({super.key, required this.size, bool lit = true}) : token = Token.star, count = lit ? 1 : 0, of = 1, gap = 0, arch = 0;
  const TokenRow.heart({super.key, required this.size, bool lit = true}) : token = Token.heart, count = lit ? 1 : 0, of = 1, gap = 0, arch = 0;
  final Token token;
  final int count, of;
  final double size, gap;

  /// How much higher the middle of the row is than its ends.
  final double arch;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(of * size + (of - 1) * gap, size + arch.abs()),
    painter: TokenPainter(token, count: count, of: of, gap: gap, arch: arch, toLeft: Directionality.of(context) == TextDirection.rtl),
  );
}

/// Paints a [TokenRow].
class TokenPainter extends CustomPainter {
  const TokenPainter(this.token, {this.count = 1, this.of = 1, this.gap = 0, this.arch = 0, this.toLeft = false});
  final Token token;
  final int count, of;
  final double gap, arch;

  /// The first one is on the right.
  final bool toLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.width - (of - 1) * gap) / of, line = (side * .06).clamp(1.2, 4.0), thick = side * .07;
    final r = side / 2 - line, look = token.look, ends = max(1, of - 1) / 2;
    Path at(Offset middle, double r) => token.shape.transform(Float64List.fromList([r, 0, 0, 0, 0, r, 0, 0, 0, 0, 1, 0, middle.dx, middle.dy, 0, 1]));
    for (var i = 0; i < of; i++) {
      final place = toLeft ? of - 1 - i : i, off = of == 1 ? 0.0 : ((i - ends) / ends).abs();
      final middle = Offset(place * (side + gap) + side / 2, side / 2 + (arch < 0 ? -arch * (1 - off) : arch * off));
      final face = at(middle - Offset(0, thick / 2), r), back = at(middle + Offset(0, thick / 2), r);
      final ink = Paint()
        ..color = Slab.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = line * 2
        ..strokeJoin = StrokeJoin.round;
      canvas
        ..drawPath(back, ink)
        ..drawPath(face, ink);
      if (i >= count) {
        canvas
          ..drawPath(back, Paint()..color = const Color(0xFF241345))
          ..drawPath(face, Paint()..color = const Color(0xFF4B3680));
        continue;
      }
      canvas
        ..drawPath(back, Paint()..color = look.side)
        ..drawPath(
          face,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [look.light, look.face, Color.lerp(look.face, look.side, .4)!],
              stops: const [.05, .5, 1],
            ).createShader(Rect.fromCircle(center: middle, radius: r)),
        )
        // The light on it.
        ..drawPath(at(middle - Offset(0, thick / 2 + r * .1), r * .56), Paint()..color = Colors.white.withValues(alpha: .26));
    }
  }

  @override
  bool shouldRepaint(TokenPainter old) =>
      old.token != token || old.count != count || old.of != of || old.gap != gap || old.arch != arch || old.toLeft != toLeft;
}
