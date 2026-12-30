import 'dart:math';
import 'dart:ui' as ui;
import 'dart:ui' show PointMode, lerpDouble;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../widgets/show_time.dart';
import '../../../widgets/still_paint.dart';

/// How the lightning of ⚔️ الثأر parts the screen between the two players.
@immutable
class SplitPose {
  const SplitPose({
    required this.middle,
    required this.angle,
    required this.floor,
    required this.first,
    required this.second,
    this.slant = 0,
    this.apart = 0,
    this.bolt = 1,
  });

  /// Where the middle of the lightning is.
  final Offset middle;

  /// Which way it runs: across the screen at 0, with the first player above it
  /// and the second below, and down the screen at a quarter turn, with the
  /// first on the right.
  final double angle;

  /// Where the colors end, and how much further down that is on the left.
  final double floor, slant;

  /// How far each half is drawn away from the lightning.
  final double apart;

  /// How much of the lightning is there, from its beginning on.
  final double bolt;

  final Color first, second;

  static SplitPose lerp(SplitPose a, SplitPose b, double t) => SplitPose(
    middle: Offset.lerp(a.middle, b.middle, t)!,
    angle: lerpDouble(a.angle, b.angle, t)!,
    floor: lerpDouble(a.floor, b.floor, t)!,
    slant: lerpDouble(a.slant, b.slant, t)!,
    apart: lerpDouble(a.apart, b.apart, t)!,
    bolt: lerpDouble(a.bolt, b.bolt, t)!,
    first: Color.lerp(a.first, b.first, t)!,
    second: Color.lerp(a.second, b.second, t)!,
  );

  SplitPose copyWith({Offset? middle, double? apart, double? bolt, Color? first, Color? second}) => SplitPose(
    middle: middle ?? this.middle,
    angle: angle,
    floor: floor,
    slant: slant,
    apart: apart ?? this.apart,
    bolt: bolt ?? this.bolt,
    first: first ?? this.first,
    second: second ?? this.second,
  );

  Offset get _along => Offset(cos(angle), sin(angle));

  /// Square to the lightning, towards the first player.
  Offset get across => Offset(sin(angle), -cos(angle));

  /// The lightning: how long a stroke of it is, how far that leans over to
  /// each side, and how far it jumps back before the next.
  static const _stroke = 122.0, _lean = 15.0, _back = 18.0;

  /// The corners of the lightning, past both ends of the screen. The same for
  /// someone who looks at it from the other side.
  List<Offset> _line(Size size) {
    final n = (size.longestSide / _stroke).ceil() + 1;
    Offset at(double s, double d) => middle + _along * s + across * d;
    return [
      for (var i = -n; i <= n; i++) ...[at((i - .5) * _stroke - _back / 2, _lean), at((i + .5) * _stroke + _back / 2, -_lean)],
    ];
  }

  /// All of the screen on one side of it.
  Path half(Size size, {required bool first}) {
    final out = across * (first ? 1 : -1), line = [for (final p in _line(size)) p + out * apart];
    return Path()..addPolygon([...line, line.last + out * size.longestSide * 2, line.first + out * size.longestSide * 2], true);
  }

  /// Above the floor.
  Path _room(Size size) => Path()..addPolygon([Offset.zero, Offset(size.width, 0), Offset(size.width, floor - slant / 2), Offset(0, floor + slant / 2)], true);

  /// Where a half is brightest: about its middle.
  Offset _heart(Size size, {required bool first}) =>
      middle + across * (first ? 1 : -1) * (apart + .25 * (across.dx.abs() * size.width + across.dy.abs() * min(floor, size.height)));

  @override
  bool operator ==(Object other) =>
      other is SplitPose &&
      other.middle == middle &&
      other.angle == angle &&
      other.floor == floor &&
      other.slant == slant &&
      other.apart == apart &&
      other.bolt == bolt &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(middle, angle, floor, slant, apart, bolt, first, second);
}

/// Cuts what stands in a half off at the lightning and the floor.
class HalfClipper extends CustomClipper<Path> {
  const HalfClipper(this.pose, {required this.first});
  final SplitPose pose;
  final bool first;

  @override
  Path getClip(Size size) => Path.combine(PathOperation.intersect, pose.half(size, first: first), pose._room(size));

  @override
  bool shouldReclip(HalfClipper old) => old.pose != pose || old.first != first;
}

/// The two halves in the colors of the players and the lightning between them,
/// all over the screen. A new [pose] is gone over to.
class SplitField extends ImplicitlyAnimatedWidget {
  const SplitField({
    super.key,
    required this.pose,
    required this.opening,
    required this.stands,
    super.duration = const Duration(milliseconds: 460),
    super.curve = Curves.easeInOutCubic,
  });
  final SplitPose pose;

  /// Stands in the halves, with the lightning in front of it.
  final Widget stands;

  /// The halves come in from both sides, and the lightning strikes where they
  /// meet: how far that is, in milliseconds.
  final Animation<double> opening;

  /// When the halves start, when they meet, and when the lightning is down.
  static const starts = 240.0, meets = 560.0, struck = 660.0;

  /// What [pose] looks like at [t].
  static SplitPose opened(SplitPose pose, double t) => t >= struck
      ? pose
      // From just outside of the screen.
      : pose.copyWith(
          apart: pose.apart + pose.middle.dx * 1.35 * (1 - span(t, starts, meets, Curves.easeInQuad)),
          bolt: pose.bolt * span(t, meets - 20, struck),
        );

  @override
  ImplicitlyAnimatedWidgetState<SplitField> createState() => _SplitFieldState();
}

class _PoseTween extends Tween<SplitPose> {
  _PoseTween({super.begin});

  @override
  SplitPose lerp(double t) => SplitPose.lerp(begin!, end!, t);
}

class _SplitFieldState extends ImplicitlyAnimatedWidgetState<SplitField> {
  _PoseTween? _pose;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) => _pose = visitor(_pose, widget.pose, (value) => _PoseTween(begin: value as SplitPose)) as _PoseTween?;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: Listenable.merge([animation, widget.opening]),
      child: widget.stands,
      builder: (_, stands) {
        final pose = SplitField.opened(_pose!.evaluate(animation), widget.opening.value);
        return Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: StillPaint(painter: _HalvesPainter(pose))),
            stands!,
            RepaintBoundary(child: _Bolt(pose)),
          ],
        );
      },
    ),
  );
}

/// The lightning, which is never still.
class _Bolt extends StatefulWidget {
  const _Bolt(this.pose);
  final SplitPose pose;

  @override
  State<_Bolt> createState() => _BoltState();
}

class _BoltState extends State<_Bolt> with SingleTickerProviderStateMixin {
  late final _alive = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _alive.stop() : _alive.repeat();
  }

  @override
  void dispose() {
    _alive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BoltPainter(widget.pose, _alive));
}

class _HalvesPainter extends StillPainter {
  const _HalvesPainter(this.pose);
  final SplitPose pose;

  @override
  Object get traits => pose.copyWith(bolt: 0);
  @override
  double over(Size size) => 0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipPath(pose._room(size));
    for (final first in [true, false]) {
      canvas
        ..save()
        ..clipPath(pose.half(size, first: first));
      _fill(canvas, size, pose._heart(size, first: first), first ? pose.first : pose.second);
      canvas.restore();
    }
  }

  /// The page of a comic book: rays out of the middle, and dots that grow
  /// towards the edges.
  void _fill(Canvas canvas, Size size, Offset heart, Color color) {
    final all = Offset.zero & size, reach = max(size.width, min(pose.floor, size.height)) * .78;
    canvas.drawRect(
      all,
      Paint()
        ..shader = RadialGradient(
          colors: [Color.lerp(color, Colors.white, .34)!, color, _deep(color)],
          stops: const [0, .42, 1],
        ).createShader(Rect.fromCircle(center: heart, radius: reach)),
    );
    const rays = 13;
    final ray = Path();
    for (var i = 0; i < rays; i++) {
      final a = (i + .3) * 2 * pi / rays, wide = .5 * pi / rays * (i.isEven ? 1 : .7);
      ray
        ..moveTo(heart.dx, heart.dy)
        ..lineTo(heart.dx + cos(a - wide) * reach * 2, heart.dy + sin(a - wide) * reach * 2)
        ..lineTo(heart.dx + cos(a + wide) * reach * 2, heart.dy + sin(a + wide) * reach * 2)
        ..close();
    }
    canvas.drawPath(
      ray,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .2), Colors.white.withValues(alpha: .04)],
          stops: const [.12, .5, 1],
        ).createShader(Rect.fromCircle(center: heart, radius: reach)),
    );
    const gap = 13.0, sizes = 5;
    final dots = List.generate(sizes, (_) => <Offset>[]);
    for (var row = 0; row * gap * .87 < min(size.height, pose.floor + 20); row++) {
      for (var x = row.isEven ? 0.0 : gap / 2; x < size.width; x += gap) {
        final p = Offset(x, row * gap * .87), big = (((p - heart).distance / reach - .5) * 9).floor();
        if (big >= 0) dots[min(big, sizes - 1)].add(p);
      }
    }
    final dot = Paint()
      ..color = Color.lerp(color, _night, .8)!.withValues(alpha: .2)
      ..strokeCap = StrokeCap.round;
    for (final (i, some) in dots.indexed) {
      canvas.drawPoints(PointMode.points, some, dot..strokeWidth = 2.4 + 1.8 * i);
    }
  }

  static const _night = Color(0xFF1C0B38);

  /// The same color in the shadow. Mixed with black it would be a muddy one.
  static Color _deep(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness(hsl.lightness * .56).toColor();
  }
}

/// What the lightning is made of, from the back to the front. Of each there is
/// a piece on a picture, one stroke long, that is drawn over and over: all of
/// it is a single thing to draw, however wide the light around it is.
///
/// They are all on the same picture, one under the other. Where the engine
/// draws with Skia (Android 9 and older) it compares the pictures of two
/// brushes that follow each other, and does that on a thread on which it must
/// not touch them: now and then the whole game was gone in the middle of a
/// duel. A picture is never compared with itself.
enum _Strokes {
  light,
  body,
  hot;

  static const _ink = Color(0xFF2A0F3A), _core = Color(0xFFFFF7D6);

  /// The light around it: how wide, and how much of it is left there. They are
  /// plain lines, one inside the other.
  static const _rings = [(74.0, .05), (68.0, .085), (62.0, .14), (56.0, .21), (50.0, .3), (44.0, .4), (38.0, .51), (32.0, .62), (26.0, .72)];

  /// Draws it along [line].
  void _draw(Canvas canvas, Path line) {
    switch (this) {
      case light:
        var under = 0.0;
        for (final (wide, all) in _rings) {
          canvas.drawPath(line, _pen(wide, AppColors.gold.withValues(alpha: (all - under) / (1 - under)))..strokeJoin = StrokeJoin.round);
          under = all;
        }
      case body:
        canvas
          ..drawPath(line, _pen(18, _ink))
          ..drawPath(line, _pen(11.5, const Color(0xFFFFB81F)))
          ..drawPath(line, _pen(5, _core));
      case hot:
        canvas.drawPath(line, _pen(6.8, _core));
    }
  }

  static Paint _pen(double wide, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = wide
    ..strokeMiterLimit = 5
    ..color = color;

  /// How far it is to the edge from the middle, and how sharp the picture is.
  static const _far = 64.0, _sharp = 3.0;

  static final _paint = Paint()
    ..shader = ImageShader(
      _make(),
      TileMode.repeated,
      TileMode.clamp,
      (Matrix4.translationValues(0, -_far, 0)..scaleByDouble(1 / _sharp, 1 / _sharp, 1, 1)).storage,
      filterQuality: FilterQuality.low,
    );

  static ui.Image _make() {
    // It lies across, from the middle of the lightning on.
    const lying = SplitPose(middle: Offset.zero, angle: 0, floor: 0, first: _gone, second: _gone);
    final line = Path()..addPolygon(lying._line(const Size.square(SplitPose._stroke * 3)), false);
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(_sharp);
    for (final one in values) {
      canvas.save();
      one._draw(canvas..translate(0, (2 * one.index + 1) * _far), line);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync((SplitPose._stroke * _sharp).round(), (2 * _far * _sharp).round() * values.length);
    picture.dispose();
    return image;
  }

  /// So [much] of it is seen, as far as [reach] on both sides of the origin.
  void paint(Canvas canvas, double reach, double much) => canvas
    ..save()
    ..translate(0, -2 * index * _far)
    ..drawRect(Rect.fromLTRB(-reach, (2 * index - 1) * _far, reach, (2 * index + 1) * _far), _paint..color = Colors.black.withValues(alpha: much.clamp(0, 1)))
    ..restore();

  static const _gone = Color(0x00000000);
}

class _BoltPainter extends CustomPainter {
  _BoltPainter(this.pose, this.time) : super(repaint: time);
  final SplitPose pose;
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    if (pose.floor < size.height) _edge(canvas, size);
    // Not there while the halves are away from each other.
    final here = pose.bolt > 0 ? 1 - span(pose.apart, 0, 60) : 0.0;
    if (here <= 0) return;
    canvas.save();
    if (pose.floor - pose.slant.abs() / 2 < size.height) canvas.clipPath(pose._room(size));
    final t = time.value, along = pose._along, reach = size.longestSide;
    if (pose.bolt < 1) {
      // As far as it has come, from its beginning at the edge of the screen.
      final from = along.dy.abs() > .5 ? -pose.middle.dy : -pose.middle.dx, to = lerpDouble(from, -from * 1.3, pose.bolt)!;
      final side = pose.across * reach, end = pose.middle + along * to;
      canvas.clipPath(Path()..addPolygon([end + side, end - side, end - side - along * reach * 2, end + side - along * reach * 2], true));
    }
    // It flickers: two waves that never meet at the same place.
    final live = .5 + .5 * sin(2 * pi * t * 23) * sin(2 * pi * t * 9);
    canvas
      ..save()
      ..translate(pose.middle.dx, pose.middle.dy)
      ..rotate(pose.angle)
      ..save()
      ..scale(1, .94 + .12 * live);
    _Strokes.light.paint(canvas, reach, (.34 + .3 * live) * here);
    canvas.restore();
    _Strokes.body.paint(canvas, reach, here);
    _Strokes.hot.paint(canvas, reach, live * here);
    canvas.restore();
    _twigs(canvas, size, here);
    canvas.restore();
  }

  /// The thin lightnings that jump off the big one, each for a moment.
  void _twigs(Canvas canvas, Size size, double here) {
    final beat = (time.value * 56).floor(), along = pose._along, long = along.dx.abs() * size.width + along.dy.abs() * min(pose.floor, size.height);
    for (var k = 0; k < 3; k++) {
      final r = Random(beat ~/ 2 * 7 + k * 131);
      if (r.nextDouble() < .45) continue;
      final way = pose.across * (r.nextBool() ? 1 : -1);
      var p = pose.middle + along * (r.nextDouble() - .5) * long;
      final path = Path()..moveTo(p.dx, p.dy);
      for (var i = 0; i < 4; i++) {
        p += way * (8 + r.nextDouble() * 9) + along * (r.nextDouble() - .5) * 24;
        path.lineTo(p.dx, p.dy);
      }
      canvas
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = AppColors.gold.withValues(alpha: .5 * here),
        )
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = Colors.white.withValues(alpha: here),
        );
    }
  }

  /// The golden edge of the floor, as wide as the halves have come.
  void _edge(Canvas canvas, Size size) {
    final a = Offset(0, pose.floor + pose.slant / 2), b = Offset(size.width, pose.floor - pose.slant / 2);
    final open = min(pose.apart / size.width * 1.2, .5);
    for (final (from, to) in open > 0 ? [(a, Offset.lerp(a, b, .5 - open)!), (Offset.lerp(a, b, .5 + open)!, b)] : [(a, b)]) {
      if (from == to) continue;
      canvas
        ..drawLine(
          from,
          to,
          Paint()
            ..color = _Strokes._ink
            ..strokeWidth = 13,
        )
        ..drawLine(
          from,
          to,
          Paint()
            ..color = AppColors.gold
            ..strokeWidth = 6,
        )
        ..drawLine(
          from - const Offset(0, 1.6),
          to - const Offset(0, 1.6),
          Paint()
            ..color = const Color(0xFFFFEBA8)
            ..strokeWidth = 1.6,
        );
    }
  }

  @override
  bool shouldRepaint(_BoltPainter old) => old.pose != pose || old.time != time;
}
