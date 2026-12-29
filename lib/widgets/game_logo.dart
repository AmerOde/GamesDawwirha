import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'game_icon.dart';
import 'show_time.dart';
import 'show_title.dart';
import 'still_picture.dart';

/// «دوّرها» as on the icon of the app: golden letters on a plaque, under a
/// crown. The letters are one picture, so nothing can take them apart.
///
/// Every place on it is in the units of that icon, [size].
class GameLogo extends StatefulWidget {
  const GameLogo({super.key, required this.width, this.clock, this.starts = 0});

  final double width;

  /// Brings it on, in milliseconds, from [starts] on: the plaque opens, the
  /// word is hammered on it, and the crown falls on top. Without a clock it is
  /// all there.
  final Animation<double>? clock;
  final double starts;

  /// When the word hits the plaque, and when the crown lands.
  static const hits = 380.0, crowned = 760.0;

  static const size = Size(944, 596);
  static const aspect = 596 / 944;
  static const _word = Rect.fromLTWH(83, 155, 776, 353), _crown = Rect.fromLTWH(329, 3, 266, 210);

  /// What a logo of this [width] is made of, to have it ready before it is shown.
  static List<ImageProvider> pictures(BuildContext context, double width) => [
    for (final (asset, at) in const [(GameArt.logoWord, _word), (GameArt.logoCrown, _crown)]) _picture(context, width, asset, at),
  ];

  static ImageProvider _picture(BuildContext context, double width, String asset, Rect at) =>
      ResizeImage.resizeIfNeeded((at.width * width / size.width * MediaQuery.devicePixelRatioOf(context)).round(), null, AssetImage(asset));

  @override
  State<GameLogo> createState() => _GameLogoState();
}

class _GameLogoState extends State<GameLogo> with SingleTickerProviderStateMixin {
  /// A light goes over the letters now and then.
  late final _light = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _light.stop() : _light.repeat();
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  double get _t => widget.clock == null ? double.infinity : widget.clock!.value - widget.starts;

  Widget _moved(Widget child, Widget Function(double t, Widget child) as) =>
      widget.clock == null ? child : AnimatedBuilder(animation: widget.clock!, child: child, builder: (_, child) => as(_t, child!));

  @override
  Widget build(BuildContext context) {
    Widget art(String asset, Rect at) => Image(
      image: GameLogo._picture(context, widget.width, asset, at),
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const SizedBox(),
    );
    return Semantics(
      label: 'دوّرها',
      header: true,
      child: SizedBox(
        width: widget.width,
        height: widget.width * GameLogo.aspect,
        child: FittedBox(
          child: SizedBox.fromSize(
            size: GameLogo.size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: StillPicture(after: widget.clock, child: _plaque()),
                ),
                Positioned.fromRect(
                  rect: GameLogo._word,
                  child: _moved(_shine(art(GameArt.logoWord, GameLogo._word)), (t, child) {
                    final down = span(t, GameLogo.hits - 190, GameLogo.hits), hit = swing(t, GameLogo.hits, fast: 30);
                    return Opacity(
                      opacity: span(down, 0, .3),
                      child: Transform.scale(scale: 1 + 1.5 * (1 - Curves.easeIn.transform(down)) - .09 * hit, child: child),
                    );
                  }),
                ),
                Positioned.fromRect(
                  rect: GameLogo._crown,
                  child: _moved(art(GameArt.logoCrown, GameLogo._crown), (t, child) {
                    final fall = span(t, GameLogo.crowned - 240, GameLogo.crowned), hit = swing(t, GameLogo.crowned, fast: 24, calm: 6);
                    return Opacity(
                      opacity: span(fall, 0, .25),
                      child: Transform.translate(
                        offset: Offset(0, -420 * (1 - Curves.easeIn.transform(fall)) - 26 * hit.abs() * span(t, GameLogo.crowned, GameLogo.crowned + 60)),
                        child: Transform.rotate(angle: .5 * (1 - fall) + .1 * hit, alignment: Alignment.bottomCenter, child: child),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Behind the word, and under it.
  Widget _plaque() => Stack(
    fit: StackFit.expand,
    children: [
      _moved(
        const CustomPaint(painter: _PlaquePainter()),
        (t, child) => Transform.scale(
          scaleX: max(0, Curves.easeOutBack.transform(span(t, 0, 300))),
          scaleY: (.5 + .5 * span(t, 0, 220, Curves.easeOut)) * (1 - .06 * swing(t, GameLogo.hits)),
          child: t <= 0 ? const SizedBox() : child,
        ),
      ),
      Positioned(
        left: 200,
        right: 200,
        bottom: 0,
        height: 92,
        child: _moved(
          const ShowTitle.cream('ألعاب الجمعات', size: 66),
          (t, child) => Transform.scale(scale: Curves.easeOutBack.transform(span(t, 620, 900)), child: t < 620 ? const SizedBox() : child),
        ),
      ),
    ],
  );

  /// Turns the picture of the word into its letters alone, in white: nothing is
  /// left of the ink around them.
  static const _letters = ColorFilter.matrix([
    ...[0, 0, 0, 0, 255],
    ...[0, 0, 0, 0, 255],
    ...[0, 0, 0, 0, 240],
    ...[0, 1.6, 0, 0, -40],
  ]);

  Widget _shine(Widget word) => Stack(
    fit: StackFit.expand,
    children: [
      word,
      AnimatedBuilder(
        animation: _light,
        child: ColorFiltered(colorFilter: _letters, child: word),
        builder: (_, child) {
          final p = span(_light.value, .28, .42);
          if (p <= 0 || p >= 1) return const SizedBox();
          final x = 1.6 - 3.2 * p;
          // A wide light and a thin one behind it.
          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(x - .34, -1),
              end: Alignment(x + .34, 1),
              colors: const [
                Color(0x00FFFFFF),
                Color(0xD9FFFFFF),
                Color(0xD9FFFFFF),
                Color(0x00FFFFFF),
                Color(0x00FFFFFF),
                Color(0xB3FFFFFF),
                Color(0x00FFFFFF),
              ],
              stops: const [.38, .43, .53, .58, .63, .66, .69],
            ).createShader(r),
            child: child,
          );
        },
      ),
    ],
  );
}

/// Plum, with a golden rim.
class _PlaquePainter extends CustomPainter {
  const _PlaquePainter();

  static const _ink = Color(0xFF2A0F3A);

  @override
  void paint(Canvas canvas, Size size) {
    final plaque = Path()
      ..moveTo(176, 520)
      ..cubicTo(82, 494, 18, 442, 18, 372)
      ..cubicTo(18, 236, 220, 146, 472, 146)
      ..cubicTo(724, 146, 926, 236, 926, 372)
      ..cubicTo(926, 442, 862, 494, 768, 520)
      ..cubicTo(676, 464, 268, 464, 176, 520)
      ..close();
    final box = plaque.getBounds();
    Paint rim(double wide, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = wide
      ..color = color;
    canvas
      ..drawPath(plaque.shift(const Offset(0, 15)), rim(30, const Color(0x59000000)))
      ..drawPath(plaque, rim(34, _ink))
      ..drawPath(
        plaque,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, -.55),
            radius: .62,
            colors: [Color(0xFFE0168C), Color(0xFF9A0F78), Color(0xFF5E0A5C)],
            stops: [0, .5, 1],
          ).createShader(box),
      );
    // The gloss on its upper half.
    canvas
      ..save()
      ..clipPath(plaque)
      ..drawOval(
        Rect.fromLTRB(box.left + 60, box.top - 250, box.right - 60, box.top + 116),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00FFFFFF), Color(0x38FFFFFF)],
            stops: [.6, 1],
          ).createShader(Rect.fromLTRB(box.left, box.top - 250, box.right, box.top + 116)),
      )
      ..restore()
      ..drawPath(plaque, rim(25, _ink))
      ..drawPath(plaque, rim(19, const Color(0xFFC96A06)))
      ..drawPath(plaque.shift(const Offset(0, -1.5)), rim(14, AppColors.gold))
      ..drawPath(plaque.shift(const Offset(0, -3.5)), rim(4, const Color(0xFFFFF3C4)));
  }

  @override
  bool shouldRepaint(_PlaquePainter old) => false;
}
