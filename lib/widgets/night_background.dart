import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'ahead.dart';
import 'art_image.dart';
import 'background_theme.dart';
import 'juice.dart';

/// The game's backdrop: a desert night with twinkling stars, a crescent moon
/// and two layers of dunes. Every screen sits on top of it.
class NightBackground extends StatefulWidget {
  const NightBackground({super.key, required this.child, this.glow, this.scene, this.veil = SceneVeil.normal, this.motes = true, this.ahead});

  final Widget child;

  /// Optional colored glow behind the content (e.g. gold on the win screen).
  final Color? glow;

  /// Optional painted scene shown instead of the drawn night, under a
  /// purple veil so text stays readable. See [BackgroundTheme].
  final GameScene? scene;

  /// How strong that veil is.
  final SceneVeil veil;

  /// Embers drifting up through the scene. Off where a still view reads better.
  final bool motes;

  /// The pictures that will be needed after this screen: see [Ahead].
  final List<ImageProvider> Function(BuildContext context)? ahead;

  /// Gets the picture of [scene] ready, for when it takes the place of another.
  static Future<void> prepare(BuildContext context, GameScene scene) => precacheImage(picture(scene), context);

  /// The picture of [scene]. It is over all of the screen, so nothing smaller
  /// than its file will do.
  static ImageProvider picture(GameScene scene) => AssetImage(scene.asset);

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
    final scene = widget.scene,
        child = switch (widget.ahead) {
          final ahead? => Ahead(ahead, child: widget.child),
          null => widget.child,
        };
    if (scene != null) {
      // No ticking animation behind a still picture.
      if (_c.isAnimating) _c.stop();
      return Stack(
        fit: StackFit.expand,
        children: [
          // One place turns into the next.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            layoutBuilder: (now, before) => Stack(fit: StackFit.expand, children: [...before, ?now]),
            // The still scene gets its own layer, so the animations on top of it
            // (Salloum, pulsing buttons) never make it repaint.
            child: RepaintBoundary(
              key: ValueKey(scene),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: BackgroundTheme.overlay),
                  // Cover never stretches: it scales evenly and crops around the
                  // scene's focus, whatever the screen's shape.
                  SoftImage(
                    NightBackground.picture(scene),
                    fit: BoxFit.cover,
                    alignment: scene.focus,
                    instead: CustomPaint(painter: _NightPainter(0, widget.glow)),
                  ),
                  // The veil: darker at the top and bottom, where the logo and the
                  // buttons sit, lighter in the middle so the scene shows.
                  DecoratedBox(decoration: BoxDecoration(gradient: BackgroundTheme.veil(widget.veil))),
                  // Dark corners pull the eye to the middle, off the busy edges.
                  const Vignette(strength: .5),
                  // The same colored glow the drawn night has (whose turn, who won).
                  if (widget.glow != null)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -.24),
                          radius: .9,
                          colors: [widget.glow!.withValues(alpha: .35), widget.glow!.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.motes) const AmbientMotes(),
          child,
        ],
      );
    }
    if (!_c.isAnimating) _c.repeat();
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => CustomPaint(painter: _NightPainter(_c.value, widget.glow)),
          ),
        ),
        child,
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

    // Crescent moon on the left, below the top bar so it never sits behind chips.
    final moonC = Offset(size.width * .13, size.height * .22);
    final moonR = size.width * .055;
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
