import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'slab.dart';
import 'still_paint.dart';

/// A thick round piece, like a coin: the letter of an answer, the number of a
/// level, the sign for right or wrong.
class Medal extends StatelessWidget {
  const Medal({super.key, required this.size, this.look = SlabLook.gold, this.core, this.child});

  /// With a letter or a number on it.
  Medal.text(String text, {Key? key, required double size, SlabLook look = SlabLook.gold, SlabLook? core})
    : this(
        key: key,
        size: size,
        look: look,
        core: core,
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: TextStyle(fontFamily: AppFonts.display, fontSize: size * (core == null ? .58 : .46), height: 1.3, color: (core ?? look).text),
        ),
      );

  /// With a sign on it.
  Medal.icon(IconData icon, {Key? key, required double size, SlabLook look = SlabLook.gold, SlabLook? core})
    : this(
        key: key,
        size: size,
        look: look,
        core: core,
        child: Icon(icon, size: size * (core == null ? .68 : .52), color: (core ?? look).text),
      );
  final double size;
  final SlabLook look;

  /// What is set into it; [look] is only the ring around that, then.
  final SlabLook? core;
  final Widget? child;

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: MedalPainter(look: look, core: core),
    child: SizedBox.square(
      dimension: size,
      child: Center(child: child),
    ),
  );
}

/// Paints a [Medal] into the middle of its box.
class MedalPainter extends StillPainter {
  const MedalPainter({required this.look, this.core, this.ring});
  final SlabLook look;
  final SlabLook? core;

  /// How wide the ring around the [core] is.
  final double? ring;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2, at = size.center(Offset.zero), line = (r * .1).clamp(1.5, 3.0), thick = r * .13;
    void disc(double radius, SlabLook look, {double light = .7}) {
      final box = Rect.fromCircle(center: at, radius: radius);
      canvas
        ..drawCircle(
          at,
          radius,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [look.light, look.face, Color.lerp(look.face, look.side, .3)!],
              stops: const [0, .6, 1],
            ).createShader(box),
        )
        ..drawCircle(
          at,
          radius - line * .4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = line * .7
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: light),
                Colors.white.withValues(alpha: .08),
              ],
            ).createShader(box),
        );
    }

    canvas
      ..drawCircle(at + Offset(0, thick + line), r, Paint()..color = const Color(0x47000000))
      // Its side sticks out below, so that all of it stays in the box.
      ..drawCircle(at, r, Paint()..color = Slab.ink)
      ..drawCircle(at, r - line, Paint()..color = look.side)
      ..save()
      ..translate(0, -thick / 2);
    disc(r - line - thick / 2, look);
    if (core case final core?) {
      final inner = (r - line - thick / 2) - (ring ?? r * .2);
      canvas.drawCircle(at, inner + line * .7, Paint()..color = Slab.ink);
      disc(inner, core, light: .35);
    }
    canvas.restore();
  }

  @override
  Object get traits => (look, core, ring);

  @override
  double over(Size size) => size.shortestSide * .14;
}
