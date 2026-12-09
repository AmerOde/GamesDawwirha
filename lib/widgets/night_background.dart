import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The game's backdrop: a desert night with twinkling stars, a crescent moon
/// and two layers of dunes. Every screen sits on top of it.
class NightBackground extends StatefulWidget {
  const NightBackground({super.key, required this.child, this.glow});

  final Widget child;

  /// Optional colored glow behind the content (e.g. gold on the win screen).
  final Color? glow;

  @override
  State<NightBackground> createState() => _NightBackgroundState();
}

class _NightBackgroundState extends State<NightBackground> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: _NightPainter(_c.value, widget.glow)),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _NightPainter extends CustomPainter {
  _NightPainter(this.t, this.glow);

  final double t;
  final Color? glow;

  static final _stars = List.generate(70, (i) {
    final r = Random(i * 31 + 5);
    return (r.nextDouble(), r.nextDouble() * .62, .6 + r.nextDouble() * 1.6, r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.nightTop, AppColors.nightMid, AppColors.nightBottom],
          stops: [0, .55, 1],
        ).createShader(rect),
    );

    if (glow != null) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height * .38),
        size.width * .8,
        Paint()
          ..shader = RadialGradient(
            colors: [glow!.withValues(alpha: .35), glow!.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: Offset(size.width / 2, size.height * .38), radius: size.width * .8)),
      );
    }

    // Stars twinkle on their own phase.
    final star = Paint();
    for (final (x, y, r, phase) in _stars) {
      final a = .35 + .65 * (.5 + .5 * sin(2 * pi * (t * 2 + phase)));
      star.color = AppColors.cream.withValues(alpha: a * .9);
      canvas.drawCircle(Offset(x * size.width, y * size.height), r, star);
    }

    // Crescent moon (top-left; the UI reads right-to-left so it stays out of the way).
    final moonC = Offset(size.width * .16, size.height * .09);
    final moonR = size.width * .07;
    final glowR = moonR * 3;
    canvas.drawCircle(
      moonC,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [AppColors.gold.withValues(alpha: .16), AppColors.gold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: moonC, radius: glowR)),
    );
    canvas.saveLayer(Rect.fromCircle(center: moonC, radius: moonR * 1.2), Paint());
    canvas.drawCircle(moonC, moonR, Paint()..color = AppColors.sand);
    canvas.drawCircle(moonC + Offset(moonR * .45, -moonR * .25), moonR * .9, Paint()..blendMode = BlendMode.clear);
    canvas.restore();

    // Dunes: far layer then near layer.
    _dune(canvas, size, size.height * .80, 26, 1.3, AppColors.duneFar, t * .6);
    _dune(canvas, size, size.height * .88, 20, 1.9, AppColors.dune, -t * .4);
  }

  void _dune(Canvas canvas, Size size, double base, double amp, double waves, Color color, double shift) {
    final p = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 6) {
      final y = base + sin((x / size.width * waves + shift * .05) * 2 * pi) * amp;
      p.lineTo(x, y);
    }
    p
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NightPainter old) => old.t != t || old.glow != glow;
}
