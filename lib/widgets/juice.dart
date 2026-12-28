import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// The game's "juice": the small bursts, sweeps and shakes that make a tap
/// feel good. Every screen uses these same pieces, so the whole game moves
/// with one hand.

// ---------------------------------------------------------------------------
// Ambient motes: embers drifting up through the scene.
// ---------------------------------------------------------------------------

/// Slow golden embers that drift up and flicker, like sparks off the fire or
/// dust in lamplight. Paints on its own layer and ignores touches.
class AmbientMotes extends StatefulWidget {
  const AmbientMotes({super.key, this.count = 26, this.color = AppColors.gold});

  final int count;
  final Color color;

  @override
  State<AmbientMotes> createState() => _AmbientMotesState();
}

class _AmbientMotesState extends State<AmbientMotes> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(painter: _MotesPainter(_c, widget.count, widget.color), size: Size.infinite),
      ),
    );
  }
}

class _MotesPainter extends CustomPainter {
  _MotesPainter(this.anim, int count, this.color)
    : _motes = List.generate(count, (i) {
        final r = Random(i * 97 + 13);
        // x, start phase, speed (laps per 30 s), size, sway, flicker phase
        return (r.nextDouble(), r.nextDouble(), 1 + r.nextInt(3), 1.2 + r.nextDouble() * 2.4, 10 + r.nextDouble() * 26, r.nextDouble());
      }),
      super(repaint: anim);

  final Animation<double> anim;
  final Color color;
  final List<(double, double, int, double, double, double)> _motes;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    final glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final core = Paint();
    for (final (x, phase, speed, r, sway, flick) in _motes) {
      final p = (phase + t * speed) % 1.0; // 0 at the bottom, 1 at the top
      final y = size.height * (1.05 - p * 1.1);
      final dx = sin((p * 3 + flick) * 2 * pi) * sway;
      // Fade in from the bottom, out near the top, and flicker on the way.
      final life = sin(p * pi);
      final a = (life * (.55 + .45 * sin((t * 40 + flick * 7) * 2 * pi))).clamp(0.0, 1.0);
      final o = Offset(x * size.width + dx, y);
      glow.color = color.withValues(alpha: a * .5);
      core.color = Color.lerp(color, Colors.white, .5)!.withValues(alpha: a * .9);
      canvas.drawCircle(o, r * 2.6, glow);
      canvas.drawCircle(o, r * .9, core);
    }
  }

  @override
  bool shouldRepaint(_MotesPainter old) => false;
}

/// Darkens the corners so the eye goes to the middle, where the action is.
class Vignette extends StatelessWidget {
  const Vignette({super.key, this.strength = .55});

  final double strength;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: 1.05,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: strength),
          ],
          stops: const [.55, 1],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Shine sweep: a band of light that crosses a button now and then.
// ---------------------------------------------------------------------------

/// Sends a soft diagonal band of light across [child] every [every].
class ShineSweep extends StatefulWidget {
  const ShineSweep({super.key, required this.child, this.every = const Duration(milliseconds: 3200), this.enabled = true});

  final Widget child;
  final Duration every;
  final bool enabled;

  @override
  State<ShineSweep> createState() => _ShineSweepState();
}

class _ShineSweepState extends State<ShineSweep> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.every);
    if (widget.enabled) _c.repeat();
  }

  @override
  void didUpdateWidget(ShineSweep old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !_c.isAnimating) _c.repeat();
    if (!widget.enabled && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        // The sweep takes the first quarter of the cycle; the rest is rest.
        final p = (_c.value / .25).clamp(0.0, 1.0);
        // The mask stays in the tree even at rest (the band parked off the
        // edge), so the child is never rebuilt from scratch when a sweep starts.
        final x = p >= 1 ? 3.0 : -1.6 + p * 3.2;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(x - .5, -1),
            end: Alignment(x + .5, 1),
            colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .45), Colors.white.withValues(alpha: 0)],
            stops: const [.35, .5, .65],
          ).createShader(r),
          child: child,
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Press scale: cards that squish under the finger.
// ---------------------------------------------------------------------------

/// Shrinks a little under the finger and springs back, with a light tick.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, required this.onTap, this.scale = .95});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: on ? (_) => _set(true) : null,
      onTapCancel: () => _set(false),
      onTapUp: on
          ? (_) {
              _set(false);
              HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 80 : 260),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shake: the whole view jolts on a wrong answer or a bomb.
// ---------------------------------------------------------------------------

/// Call [shake] to jolt the [Shaker] it is attached to.
class ShakeController extends ChangeNotifier {
  double _power = 1;
  double get power => _power;

  void shake([double power = 1]) {
    _power = power;
    notifyListeners();
  }
}

/// Wraps a view that can jolt sideways, and flash a tint, when told to.
class Shaker extends StatefulWidget {
  const Shaker({super.key, required this.controller, required this.child, this.flash});

  final ShakeController controller;
  final Widget child;

  /// A tint that flashes over the view on each shake (e.g. coral for wrong).
  final Color? flash;

  @override
  State<Shaker> createState() => _ShakerState();
}

class _ShakerState extends State<Shaker> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_go);
  }

  @override
  void didUpdateWidget(Shaker old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_go);
      widget.controller.addListener(_go);
    }
  }

  void _go() => _c.forward(from: 0);

  @override
  void dispose() {
    widget.controller.removeListener(_go);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final t = _c.value;
        // One fixed tree at rest and while shaking: swapping it would rebuild the
        // whole view underneath and lose its state (timers, flipped cards).
        final idle = t == 0 || t == 1;
        final decay = idle ? 0.0 : 1 - t;
        final p = widget.controller.power;
        final dx = sin(t * pi * 9) * 12 * decay * p;
        final dy = cos(t * pi * 7) * 3 * decay * p;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            Transform.translate(offset: Offset(dx, dy), child: child),
            if (widget.flash != null && !idle)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(color: widget.flash!.withValues(alpha: .28 * decay * decay)),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Bursts and flying points, drawn in the overlay above everything.
// ---------------------------------------------------------------------------

/// Every place here is one in that overlay, as [centerOf] gives it: on a small
/// phone the app is drawn smaller, and a place on the glass is another one.
abstract final class Juice {
  /// Confetti-like sparks bursting out of [at].
  static void burst(BuildContext context, Offset at, {List<Color>? colors, int count = 18, double spread = 120}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || MediaQuery.disableAnimationsOf(context)) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Burst(
        at: at,
        colors: colors ?? const [AppColors.gold, AppColors.orange, AppColors.turquoise, AppColors.cream],
        count: count,
        spread: spread,
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  /// A label like "+100" that pops at [from] and flies to [to] (or up).
  static void flyText(BuildContext context, Offset from, String text, {Offset? to, Color color = AppColors.gold}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _FlyText(from: from, to: to ?? from - const Offset(0, 140), text: text, color: color, onDone: () => entry.remove()),
    );
    overlay.insert(entry);
  }

  /// The center of the widget [key] is attached to, if it is on screen.
  static Offset? centerOf(GlobalKey key) {
    final context = key.currentContext;
    final box = context?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final overlay = Overlay.maybeOf(context!, rootOverlay: true)?.context.findRenderObject();
    return box.localToGlobal(box.size.center(Offset.zero), ancestor: overlay);
  }
}

class _Burst extends StatefulWidget {
  const _Burst({required this.at, required this.colors, required this.count, required this.spread, required this.onDone});

  final Offset at;
  final List<Color> colors;
  final int count;
  final double spread;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..forward().whenComplete(widget.onDone);
  late final _bits = List.generate(widget.count, (i) {
    final r = Random();
    final a = i / widget.count * 2 * pi + r.nextDouble() * .5;
    return (a, .55 + r.nextDouble() * .45, widget.colors[i % widget.colors.length], r.nextBool(), 3.0 + r.nextDouble() * 4);
  });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(size: Size.infinite, painter: _BurstPainter(_c, widget.at, _bits, widget.spread)),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.at, this.bits, this.spread) : super(repaint: anim);

  final Animation<double> anim;
  final Offset at;
  final List<(double, double, Color, bool, double)> bits;
  final double spread;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOutCubic.transform(anim.value);
    final fade = 1 - Curves.easeIn.transform(anim.value);
    // A quick ring flash at the center.
    if (anim.value < .4) {
      final rt = anim.value / .4;
      canvas.drawCircle(
        at,
        20 + rt * spread * .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * (1 - rt)
          ..color = Colors.white.withValues(alpha: .7 * (1 - rt)),
      );
    }
    final p = Paint();
    for (final (a, dist, color, star, r) in bits) {
      final d = spread * dist * t;
      final o = at + Offset(cos(a) * d, sin(a) * d + 40 * anim.value * anim.value);
      p.color = color.withValues(alpha: fade);
      if (star) {
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.rotate(anim.value * 6 + a);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 1.6, height: r * .8), p);
        canvas.restore();
      } else {
        canvas.drawCircle(o, r * (1 - anim.value * .5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

class _FlyText extends StatefulWidget {
  const _FlyText({required this.from, required this.to, required this.text, required this.color, required this.onDone});

  final Offset from;
  final Offset to;
  final String text;
  final Color color;
  final VoidCallback onDone;

  @override
  State<_FlyText> createState() => _FlyTextState();
}

class _FlyTextState extends State<_FlyText> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final v = _c.value;
        // Pop (0–.25), hang (.25–.45), then fly and shrink to the target.
        final pop = Curves.elasticOut.transform((v / .3).clamp(0.0, 1.0));
        final fly = Curves.easeInCubic.transform(((v - .45) / .55).clamp(0.0, 1.0));
        final pos = Offset.lerp(widget.from, widget.to, fly)!;
        final scale = (.4 + pop * .8) * (1 - fly * .55);
        final opacity = v < .9 ? 1.0 : (1 - (v - .9) / .1);
        return Stack(
          children: [
            Positioned(
              left: pos.dx - 100,
              top: pos.dy - 40,
              width: 200,
              height: 80,
              child: Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale,
                  child: Center(
                    child: Text(
                      widget.text,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 46,
                        decoration: TextDecoration.none,
                        color: widget.color,
                        shadows: const [
                          Shadow(color: Color(0xCC1E1440), offset: Offset(0, 3), blurRadius: 0),
                          Shadow(color: Color(0x88000000), blurRadius: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// ---------------------------------------------------------------------------
// Count-up numbers.
// ---------------------------------------------------------------------------

/// A number that rolls from its old value to the new one.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.style, this.from, this.duration = const Duration(milliseconds: 900), this.delay = Duration.zero});

  final int value;
  final int? from;
  final TextStyle? style;
  final Duration duration;

  /// Holds the old number this long before rolling.
  final Duration delay;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: (from ?? value).toDouble(), end: value.toDouble()),
    duration: duration + delay,
    curve: Interval(delay.inMilliseconds / (duration + delay).inMilliseconds.clamp(1, 1 << 30), 1, curve: Curves.easeOutCubic),
    builder: (_, v, _) => Text('${v.round()}', style: style),
  );
}

// ---------------------------------------------------------------------------
// Danger edge: the screen's rim pulses red when time is running out.
// ---------------------------------------------------------------------------

/// A red glow around the screen's edges that beats like a heart while [on].
class DangerEdge extends StatefulWidget {
  const DangerEdge({super.key, required this.on, this.color = AppColors.coral});

  final bool on;
  final Color color;

  @override
  State<DangerEdge> createState() => _DangerEdgeState();
}

class _DangerEdgeState extends State<DangerEdge> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
    if (widget.on) _c.repeat();
  }

  @override
  void didUpdateWidget(DangerEdge old) {
    super.didUpdateWidget(old);
    if (widget.on && !_c.isAnimating) _c.repeat();
    if (!widget.on && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.on ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            // Two quick beats, then a rest: lub-dub.
            final v = _c.value;
            final beat = v < .15 ? sin(v / .15 * pi) : (v > .22 && v < .37 ? .7 * sin((v - .22) / .15 * pi) : 0.0);
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 1.0,
                  colors: [
                    Colors.transparent,
                    widget.color.withValues(alpha: .3 + .4 * beat),
                  ],
                  stops: const [.45, 1],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sun rays: a slowly turning burst of light behind a hero icon.
// ---------------------------------------------------------------------------

/// Soft light rays turning behind whatever sits on top of them.
class SunRays extends StatefulWidget {
  const SunRays({super.key, this.size = 300, this.color = AppColors.gold, this.rays = 14});

  final double size;
  final Color color;
  final int rays;

  @override
  State<SunRays> createState() => _SunRaysState();
}

class _SunRaysState extends State<SunRays> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: RotationTransition(
        turns: _c,
        child: CustomPaint(size: Size.square(widget.size), painter: _RaysPainter(widget.color, widget.rays)),
      ),
    ),
  );
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.color, this.rays);
  final Color color;
  final int rays;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    final paint = Paint()
      ..shader = RadialGradient(colors: [color.withValues(alpha: .45), color.withValues(alpha: 0)], stops: const [.15, 1]).createShader(rect);
    final step = 2 * pi / rays;
    for (var i = 0; i < rays; i++) {
      final a = i * step;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - step * .22) * r, c.dy + sin(a - step * .22) * r)
        ..lineTo(c.dx + cos(a + step * .22) * r, c.dy + sin(a + step * .22) * r)
        ..close();
      canvas.drawPath(p, paint);
    }
    canvas.drawCircle(c, r * .45, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: .35), color.withValues(alpha: 0)]).createShader(rect));
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.color != color || old.rays != rays;
}
