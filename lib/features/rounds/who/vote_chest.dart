import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../widgets/art_image.dart';
import '../../../widgets/game_icon.dart';

/// The box the votes of مين فينا go into and come out of. Its lid is a picture
/// of its own, and there is light inside.
class VoteChest extends StatelessWidget {
  const VoteChest({super.key, required this.width, this.open = 0, this.squash = 0, this.lean = 0, this.inside});

  final double width;

  /// How far the lid is up: 0 is shut, 1 as far as it goes.
  final double open;

  /// How flat it is pressed, as after a landing. Below 0 it is drawn up.
  final double squash;

  /// How far it is tipped to a side, in radians.
  final double lean;

  /// Something on its way in or out: behind the front of the box, so it comes
  /// out of it. It is as big as the box, with the mouth at [mouth].
  final Widget? inside;

  static double heightFor(double width) => width * 489 / 600;

  /// The middle of the opening, from the top left corner of a box [width] wide.
  static Offset mouth(double width) => Offset(width * .5, width * 172 / 600);

  @override
  Widget build(BuildContext context) {
    final size = Size(width, heightFor(width));
    Widget part(String art) => Image(
      image: artFor(context, art, wide: width),
      width: size.width,
      height: size.height,
      filterQuality: FilterQuality.medium,
    );
    final up = open * size.height;
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..rotateZ(lean)
        ..scaleByDouble(1 + squash * .55, 1 - squash, 1, 1),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: Offset(-up * .02, -up * .34),
              child: Transform.rotate(angle: -open * .13, alignment: const Alignment(.95, -.3), child: part(GameArt.chestLid)),
            ),
            if (open > .01) Positioned.fill(child: CustomPaint(painter: _LightInside(open))),
            if (inside != null) Positioned.fill(child: inside!),
            part(GameArt.chestBox),
          ],
        ),
      ),
    );
  }
}

/// What shines out between the lid and the box.
class _LightInside extends CustomPainter {
  const _LightInside(this.open);
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, rim = w * 174 / 600, up = open * size.height * .34;
    final gap = Path()
      ..moveTo(w * .045, rim + w * .02)
      ..lineTo(w * .97, rim + w * .02)
      ..lineTo(w * .97, rim - up * .82)
      ..lineTo(w * .045, rim - up * 1.12)
      ..close();
    canvas.drawPath(
      gap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFFFF0B4), Color(0xFFFFB52E), Color(0xFF7A2C12)],
          stops: [0, .5, 1],
        ).createShader(gap.getBounds()),
    );
    // And up into the air.
    final glow = Rect.fromCenter(center: Offset(w * .5, rim - up * .4), width: w * 1.5, height: w * (.5 + open * .7));
    canvas.drawOval(
      glow,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            AppColors.gold.withValues(alpha: .55 * min(1, open * 1.6)),
            AppColors.gold.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
  }

  @override
  bool shouldRepaint(_LightInside old) => old.open != open;
}

/// A folded vote, [width] wide, around [at]. [turn] spins it, [flip] (in
/// radians) tumbles it over: half of a turn shows its back.
void paintBallot(Canvas canvas, Offset at, double width, {double turn = 0, double flip = 0, double glow = 0}) {
  final w = width, h = width * .72, over = cos(flip);
  if (glow > 0) {
    final around = Rect.fromCircle(center: at, radius: w * 1.5);
    canvas.drawOval(
      around,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE7A8).withValues(alpha: .75 * glow),
            AppColors.gold.withValues(alpha: 0),
          ],
        ).createShader(around),
    );
  }
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(1, over.abs() < .12 ? .12 : over.abs());
  final sheet = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), Radius.circular(w * .1));
  final line = max(1.4, w * .055);
  canvas
    ..drawRRect(sheet.shift(Offset(0, w * .06)), Paint()..color = const Color(0x55000000))
    ..drawRRect(
      sheet,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: over >= 0 ? const [Color(0xFFFFFDF5), Color(0xFFF4E3BF)] : const [Color(0xFFE9D3A6), Color(0xFFF7E8C8)],
        ).createShader(sheet.outerRect),
    );
  final ink = Paint()
    ..color = AppColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = line
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (over >= 0) {
    // The flap it is folded with, and the seal that keeps it a secret.
    canvas
      ..drawPath(
        Path()
          ..moveTo(-w * .46, -h * .42)
          ..lineTo(0, h * .1)
          ..lineTo(w * .46, -h * .42),
        ink..color = const Color(0xFFB08A55),
      )
      ..drawCircle(Offset(0, h * .1), w * .15, Paint()..color = AppColors.coral)
      ..drawCircle(Offset(-w * .035, h * .05), w * .045, Paint()..color = Colors.white.withValues(alpha: .6));
    ink.color = AppColors.ink;
    canvas.drawCircle(Offset(0, h * .1), w * .15, ink..strokeWidth = line * .8);
  } else {
    canvas
      ..drawLine(Offset(-w * .28, -h * .1), Offset(w * .28, -h * .1), ink..color = const Color(0xFFB08A55))
      ..drawLine(Offset(-w * .16, h * .16), Offset(w * .28, h * .16), ink);
    ink.color = AppColors.ink;
  }
  canvas
    ..drawRRect(sheet, ink..strokeWidth = line)
    ..restore();
}
