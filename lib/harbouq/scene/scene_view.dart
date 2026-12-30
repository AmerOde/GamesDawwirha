import 'dart:math';

import 'package:flutter/material.dart';

import '../../widgets/art_image.dart';
import '../../widgets/still_picture.dart';
import 'place.dart';
import 'prop.dart';
import 'scene.dart';

/// Shows a scene: its place, and everything that stands in it, those in front
/// over those further back. It is as wide as it may be.
class SceneView extends StatelessWidget {
  const SceneView(this.scene, {super.key, this.dark = false});
  final Scene scene;

  /// The lights are off: nothing but the place itself, in the night.
  final bool dark;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: ScenePlace.aspect,
    child: LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth;
        final order = [...scene.things]..sort((a, b) => _depth(a).compareTo(_depth(b)));
        return StillPicture(
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: Image.asset(scene.place.asset, fit: BoxFit.cover, alignment: scene.place.part, filterQuality: FilterQuality.medium),
              ),
              Positioned.fill(child: ColoredBox(color: dark ? const Color(0xD90B0520) : const Color(0x33140A2C))),
              if (!dark)
                for (final t in order) ..._thing(t, wide),
            ],
          ),
        );
      },
    ),
  );

  /// What hangs in the sky is behind everything.
  static double _depth(Placed t) => t.what.home == Home.sky ? t.y - 1 : t.y;

  List<Widget> _thing(Placed t, double wide) {
    final square = scene.squareOf(t), body = scene.bodyOf(t);
    return [
      if (t.what.home == Home.ground)
        Positioned.fromRect(
          rect: Rect.fromCenter(
            center: Offset(body.center.dx, body.bottom - body.width * .02) * wide,
            width: body.width * wide * 1.12,
            height: body.width * wide * .3,
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: _Oval(colors: [Color(0xA6000000), Color(0x73000000), Color(0x00000000)], stops: [0, .5, 1]),
            ),
          ),
        ),
      Positioned.fromRect(
        rect: Rect.fromLTWH(square.left * wide, square.top * wide, square.width * wide, square.height * wide),
        child: PropPicture(t.what, flip: t.flip, tilt: t.tilt, tint: t.tint, size: square.width * wide),
      ),
    ];
  }
}

/// A light or a shadow that fills its box, however flat that is.
class _Oval extends RadialGradient {
  const _Oval({required super.colors, super.stops}) : super(radius: .5);

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    final flat = Matrix4.translationValues(rect.center.dx, rect.center.dy, 0)
      ..scaleByDouble(1, rect.height / rect.width, 1, 1)
      ..translateByDouble(-rect.center.dx, -rect.center.dy, 0, 1);
    return RadialGradient(
      radius: .5,
      colors: colors,
      stops: stops,
      transform: _As(flat),
    ).createShader(Rect.fromCenter(center: rect.center, width: rect.width, height: rect.width));
  }
}

class _As extends GradientTransform {
  const _As(this.how);
  final Matrix4 how;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => how;
}

/// The picture of one thing, as it stands there.
class PropPicture extends StatelessWidget {
  const PropPicture(this.what, {super.key, required this.size, this.flip = false, this.tilt = 0, this.tint = 0});
  final Prop what;
  final double size;
  final bool flip;

  /// In degrees.
  final int tilt, tint;

  @override
  Widget build(BuildContext context) {
    Widget picture = ArtImage(what.asset, width: size, height: size);
    if (tint != 0) picture = ColorFiltered(colorFilter: turned(tint), child: picture);
    if (flip) picture = Transform.flip(flipX: true, child: picture);
    if (tilt != 0) {
      // It leans over on its own foot.
      picture = Transform.rotate(
        angle: tilt * pi / 180,
        alignment: Alignment((flip ? 1 - what.box.center.dx : what.box.center.dx) * 2 - 1, what.box.bottom * 2 - 1),
        child: picture,
      );
    }
    return SizedBox.square(dimension: size, child: picture);
  }

  /// Turns every color by so many degrees on the wheel; greys stay as they are.
  static ColorFilter turned(int degrees) {
    final a = degrees * pi / 180, c = cos(a), s = sin(a);
    const r = .213, g = .715, b = .072;
    return ColorFilter.matrix([
      r + c * (1 - r) - s * r, g - c * g - s * g, b - c * b + s * (1 - b), 0, 0, //
      r - c * r + s * .143, g + c * (1 - g) + s * .140, b - c * b - s * .283, 0, 0, //
      r - c * r - s * (1 - r), g - c * g + s * g, b + c * (1 - b) + s * b, 0, 0, //
      0, 0, 0, 1, 0, //
    ]);
  }
}
