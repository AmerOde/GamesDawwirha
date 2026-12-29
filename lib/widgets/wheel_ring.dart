import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'game_icon.dart';
import 'show_time.dart';
import 'sprite.dart';
import 'still_picture.dart';

/// What the bulbs around the wheel do.
enum WheelLights { off, waiting, spinning, landed, party, low }

/// What moves on the wheel. Whoever moves it says so with [show], once a frame.
class WheelMotion extends ChangeNotifier {
  /// How far it is turned, clockwise, and how fast it goes: in radians.
  double turned = 0, speed = 0;

  /// How far the pointer leans.
  double lean = 0;

  /// Seconds, for whatever moves by itself.
  double clock = 0;

  /// Since when it does what it does now.
  WheelLights get lights => _lights;
  WheelLights _lights = WheelLights.off;
  double _since = 0;
  set lights(WheelLights now) {
    _lights = now;
    _since = clock;
  }

  double get lit => clock - _since;

  /// The slice it stopped on, for good. The others go dark.
  int? chosen;

  /// How far from the pointer the middle of slice [i] is now: 0 is right under it.
  double angleOf(int i, int slices) => ((i + .5) * 2 * pi / slices + turned + pi) % (2 * pi) - pi;

  void show() => notifyListeners();
}

/// A golden ring with a falcon and bulbs on a wooden stand, and the slices that
/// turn in it, each with its picture.
///
/// Every place on it is in the units of its painted frame, [size].
class WheelRing extends StatelessWidget {
  const WheelRing({super.key, required this.width, required this.pictures, required this.motion, this.front = const [], this.after, this.zoom = 1});

  final double width;

  /// One to a slice, clockwise, each [pictureSize] big.
  final List<Widget> pictures;
  final WheelMotion motion;

  /// What stands in front of it.
  final List<Widget> front;

  /// What brings it on, and how close it is ever looked at: see [StillPicture].
  final Animation<double>? after;
  final double zoom;

  static const size = Size(974, 1325);
  static const aspect = 1325 / 974;

  /// What it turns around, how far the slices go, and how far out the pegs are.
  static const hub = Offset(484.3, 677);
  static const radius = 384.0, _pegs = 352.0;

  /// The pictures on the slices: how big, how far out, and where one is when
  /// its slice is [angle] past the top.
  static const pictureSize = 152.0, _out = 262.0;
  static Offset place(double angle) => hub + Offset(sin(angle), -cos(angle)) * _out;

  /// Of the slices, clockwise.
  static const colors = [
    Color(0xFFFF6B08),
    Color(0xFF7D12BE),
    Color(0xFFFFC40A),
    Color(0xFF06C4AE),
    Color(0xFFFF4D57),
    Color(0xFF089DFB),
    Color(0xFFFF2F95),
    Color(0xFF0B3AA0),
  ];

  static const _disc = Rect.fromLTRB(484.3 - radius, 677 - radius, 484.3 + radius, 677 + radius);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * aspect,
    child: FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: _disc,
              child: AnimatedBuilder(
                animation: motion,
                // One picture that turns: nothing on it is painted again.
                child: StillPicture(after: after, zoom: zoom, child: _Slices(pictures)),
                builder: (_, child) => Transform.rotate(angle: motion.turned, child: child),
              ),
            ),
            Positioned.fromRect(
              rect: _disc,
              child: CustomPaint(painter: _OverSlices(motion, pictures.length)),
            ),
            Positioned.fill(
              child: WheelArt(GameArt.wheelFrame, wide: size.width, wheel: width),
            ),
            Positioned.fill(child: CustomPaint(painter: _Bulbs(motion))),
            ...front,
          ],
        ),
      ),
    ),
  );
}

/// A painted part of a wheel, [wide] in the units of [WheelRing] that is
/// [wheel] wide on the screen.
class WheelArt extends StatelessWidget {
  const WheelArt(this.asset, {super.key, required this.wide, required this.wheel});
  final String asset;
  final double wide, wheel;

  /// Read at the size it is shown.
  static ImageProvider picture(BuildContext context, String asset, {required double wide, required double wheel}) =>
      ResizeImage.resizeIfNeeded((wide * wheel / WheelRing.size.width * MediaQuery.devicePixelRatioOf(context)).round(), null, AssetImage(asset));

  @override
  Widget build(BuildContext context) => Image(
    image: picture(context, asset, wide: wide, wheel: wheel),
    fit: BoxFit.fill,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => const SizedBox(),
  );
}

/// The slices with their pictures, spokes and pegs, as they lie at angle 0.
class _Slices extends StatelessWidget {
  const _Slices(this.pictures);
  final List<Widget> pictures;

  @override
  Widget build(BuildContext context) {
    const r = WheelRing.radius, out = WheelRing._out, big = WheelRing.pictureSize;
    final slice = 2 * pi / pictures.length;
    return CustomPaint(
      painter: _SlicesPainter(pictures.length),
      child: Stack(
        children: [
          for (final (i, picture) in pictures.indexed)
            Positioned.fromRect(
              rect: Rect.fromCenter(center: Offset(r + out * sin((i + .5) * slice), r - out * cos((i + .5) * slice)), width: big, height: big),
              child: Transform.rotate(angle: (i + .5) * slice, child: picture),
            ),
        ],
      ),
    );
  }
}

const _line = Color(0xFF3A1206), _goldDark = Color(0xFFE0850F), _goldLight = Color(0xFFFFF0B8);

class _SlicesPainter extends CustomPainter {
  const _SlicesPainter(this.slices);
  final int slices;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2, slice = 2 * pi / slices, box = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < slices; i++) {
      final from = -pi / 2 + i * slice, color = WheelRing.colors[i % WheelRing.colors.length];
      canvas.drawArc(
        box,
        from,
        slice,
        true,
        Paint()
          ..shader = RadialGradient(
            colors: [Color.lerp(color, Colors.black, .26)!, color, Color.lerp(color, Colors.white, .16)!],
            stops: const [.38, .74, 1],
          ).createShader(box),
      );
      // The light on its glaze, near the edge.
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * .865),
        from + .13 * slice,
        .56 * slice,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .042
          ..shader = SweepGradient(
            colors: const [Color(0x00FFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
            stops: const [0, .42, 1],
            endAngle: .56 * slice,
            transform: GradientRotation(from + .13 * slice),
          ).createShader(box),
      );
    }
    for (var i = 0; i < slices; i++) {
      final a = -pi / 2 + i * slice, way = Offset(cos(a), sin(a)), side = Offset(-sin(a), cos(a));
      void line(double wide, Color color, [double off = 0]) => canvas.drawLine(
        c + way * (r * .3) + side * off,
        c + way * WheelRing._pegs + side * off,
        Paint()
          ..strokeWidth = wide
          ..color = color,
      );
      line(17, _line);
      line(10.5, _goldDark);
      line(6, AppColors.gold, -1.6);
      line(2, _goldLight, -2.6);
    }
    for (var i = 0; i < slices; i++) {
      _peg(canvas, c, i * slice);
    }
  }

  @override
  bool shouldRepaint(_SlicesPainter old) => old.slices != slices;
}

/// The golden peg on a wheel around [c], [angle] past the top.
void _peg(Canvas canvas, Offset c, double angle) {
  final at = c + Offset(sin(angle), -cos(angle)) * WheelRing._pegs;
  canvas
    ..drawCircle(at, 20, Paint()..color = _line)
    ..drawCircle(
      at,
      15.5,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.3, -.4),
          radius: .95,
          colors: [_goldLight, AppColors.gold, _goldDark],
          stops: [0, .5, 1],
        ).createShader(Rect.fromCircle(center: at, radius: 15.5)),
    )
    ..drawCircle(at + const Offset(-5, -6), 4, Paint()..color = Colors.white.withValues(alpha: .95));
}

/// What lies over the slices and does not turn with them: their blur at full
/// speed, the shadow of the ring, and at the end the light on the chosen one.
class _OverSlices extends CustomPainter {
  _OverSlices(this.motion, this.slices) : super(repaint: motion);
  final WheelMotion motion;
  final int slices;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2, box = Rect.fromCircle(center: c, radius: r);
    _blur(canvas, c, r, box);
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = const RadialGradient(colors: [Color(0x00140A24), Color(0x00140A24), Color(0x7A140A24)], stops: [0, .86, 1]).createShader(box),
    );
    if (motion.chosen case final i?) _light(canvas, c, r, i);
  }

  /// Faster than the eye: the colors run into each other. It turns slower than
  /// the wheel, or it would seem to jump.
  void _blur(Canvas canvas, Offset c, double r, Rect box) {
    final fast = Curves.easeInOut.transform(((motion.speed.abs() - 6) / 9).clamp(0, 1));
    if (fast == 0) return;
    Color thin(Color color, double a) => color.withValues(alpha: a * fast);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(motion.turned * .16)
      ..translate(-c.dx, -c.dy)
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = SweepGradient(
            colors: [for (var i = 0; i <= slices; i++) thin(WheelRing.colors[i % slices % WheelRing.colors.length], .88)],
          ).createShader(box),
      )
      ..restore()
      // Where the pictures and the pegs go round.
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [thin(Colors.white, 0), thin(Colors.white, .20), thin(_goldLight, .26), thin(Colors.white, .16), thin(Colors.white, 0)],
            stops: const [.44, .58, .68, .80, .87],
          ).createShader(box),
      )
      ..drawCircle(
        c,
        WheelRing._pegs,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 26
          ..color = thin(AppColors.gold, .55),
      );
  }

  void _light(Canvas canvas, Offset c, double r, int i) {
    final t = motion.lit, slice = 2 * pi / slices, box = Rect.fromCircle(center: c, radius: r);
    final wedge = Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(box, -pi / 2 + i * slice + motion.turned, slice, false)
      ..close();
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(box)
        ..addPath(wedge, Offset.zero),
      Paint()..color = const Color(0xFF12082A).withValues(alpha: .66 * span(t, .05, .4)),
    );
    // Its picture is on its way out: only its color stays.
    final a = motion.angleOf(i, slices),
        spot = Rect.fromCircle(center: c + Offset(sin(a), -cos(a)) * WheelRing._out, radius: 112),
        color = WheelRing.colors[i % WheelRing.colors.length];
    canvas
      ..drawOval(spot, Paint()..shader = RadialGradient(colors: [color, color, color.withValues(alpha: 0)], stops: const [0, .74, 1]).createShader(spot))
      ..drawPath(wedge, Paint()..color = Colors.white.withValues(alpha: .85 * (1 - span(t, 0, .45, Curves.easeOut))));
    final beat = .7 + .3 * cos(t * 11);
    for (final (wide, color) in [
      (34.0, AppColors.gold.withValues(alpha: .22 * beat)),
      (20.0, AppColors.gold.withValues(alpha: .5 * beat)),
      (9.0, _goldLight),
    ]) {
      canvas.drawPath(
        wedge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = wide * span(t, 0, .15)
          ..color = color,
      );
    }
    // The two pegs next to it are in the light too.
    _peg(canvas, c, i * slice + motion.turned);
    _peg(canvas, c, (i + 1) * slice + motion.turned);
  }

  @override
  bool shouldRepaint(_OverSlices old) => old.motion != motion || old.slices != slices;
}

/// The bulbs of the ring and the two lanterns on the stand. In the painted
/// frame they are off.
class _Bulbs extends CustomPainter {
  _Bulbs(this.motion) : super(repaint: motion);
  final WheelMotion motion;

  /// Where they are painted: degrees from the top, clockwise, and how far out.
  static const _places = [
    (.6, 438.0),
    (15.2, 440.0),
    (28.0, 441.0),
    (42.3, 439.0),
    (56.3, 437.0),
    (70.7, 436.0),
    (86.0, 432.0),
    (100.7, 434.0),
    (115.5, 432.0),
    (130.1, 429.0),
    (146.7, 427.0),
    (163.0, 430.0),
    (179.7, 431.0),
    (197.0, 429.0),
    (212.8, 426.0),
    (229.5, 424.0),
    (244.6, 430.0),
    (259.2, 432.0),
    (274.4, 433.0),
    (289.1, 434.0),
    (303.9, 435.0),
    (318.7, 435.0),
    (333.4, 438.0),
    (346.2, 439.0),
  ];

  /// How bright bulb [i] is.
  double _on(int i) {
    final t = motion.lit, n = _places.length;
    double soft(double x) => Curves.easeInOut.transform(x.clamp(0, 1));
    return switch (motion.lights) {
      WheelLights.off => 0,
      // They go on one after the other, and then every third one takes a rest.
      WheelLights.waiting => span(t, i * .022, i * .022 + .12) * (1 - .9 * soft(1.6 * cos(2 * pi * (i / 3 - t * .8)) - .5)),
      // Two comets, along with the wheel.
      WheelLights.spinning => () {
        final head = motion.turned.abs() * n / (2 * pi) * .5, behind = ((motion.speed < 0 ? i : -i) + head) % (n / 2);
        return max(.10, 1 - behind / 7.5);
      }(),
      WheelLights.landed => t < 1.1 ? (t * 6 % 1 < .55 ? 1 : .08) : .82 + .18 * sin(t * 3 + i),
      WheelLights.party => soft(.5 + 1.2 * sin(2 * pi * (t * 2.2 + i / 2))),
      WheelLights.low => .16 + .06 * sin(t * 2 + i * 1.7),
    };
  }

  static final _bulbs = [for (final (degrees, out) in _places) WheelRing.hub + Offset(sin(degrees * pi / 180), -cos(degrees * pi / 180)) * out];

  /// What makes a bulb dark, and its light.
  static final _dark = Sprite(side: 48, draw: (canvas) => canvas.drawCircle(Offset.zero, 22.5, Paint()..color = const Color(0x9E7A3505)));
  static final _halo = Sprite(
    side: 122,
    blend: BlendMode.plus,
    draw: (canvas) => canvas.drawCircle(
      Offset.zero,
      60,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF6D0), Color(0xB8FFCB55), Color(0x40FF9A2A), Color(0x00FF9A2A)],
          stops: [.18, .36, .62, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 60)),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final on = [for (var i = 0; i < _bulbs.length; i++) _on(i).clamp(0.0, 1.0)];
    _dark.paint(canvas, _bulbs.length, (i) => (_bulbs[i], 1, 1 - on[i]));
    _halo.paint(canvas, _bulbs.length, (i) => (_bulbs[i], 1, on[i]));
    final flame = .24 + .05 * sin(motion.clock * 9) + .04 * sin(motion.clock * 23);
    for (final at in const [Offset(116, 1164), Offset(858, 1164)]) {
      final light = Rect.fromCircle(center: at, radius: 150);
      canvas.drawOval(
        light,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFB52E).withValues(alpha: flame),
              const Color(0x00FFB52E),
            ],
          ).createShader(light),
      );
    }
  }

  @override
  bool shouldRepaint(_Bulbs old) => old.motion != motion;
}
