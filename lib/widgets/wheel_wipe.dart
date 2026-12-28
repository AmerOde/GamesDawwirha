import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'game_icon.dart';
import 'show_time.dart';
import 'wheel_ring.dart';

/// Goes from one part of the night to the next: the wheel closes over the
/// screen, with the name of the game in the middle, and opens again on what
/// has taken its place meanwhile.
///
/// What only goes on in the same part changes with [softly].
class WheelWipe extends StatefulWidget {
  const WheelWipe({super.key, required this.child, required this.part, required this.softly});

  /// Another key is another screen.
  final Widget child;

  /// The part of the night that [child] is in.
  final Object part;
  final Widget Function(Widget child) softly;

  /// When the screen is covered, when it starts to open, and when it is open,
  /// in milliseconds.
  static const covered = 330.0, opens = 520.0, open = 880.0;

  /// A new screen may come on from here on, as far as it is seen.
  static const comes = 420.0;

  /// The same over everything there is: [change] puts one screen in place of
  /// another while the wheel is closed.
  static void over(BuildContext context, VoidCallback change) {
    if (MediaQuery.disableAnimationsOf(context)) return change();
    Sfx.instance.play(Sound.wipe);
    late final OverlayEntry wheel;
    wheel = OverlayEntry(
      builder: (_) => _Over(
        onCovered: change,
        onOpen: () => wheel
          ..remove()
          ..dispose(),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(wheel);
  }

  @override
  State<WheelWipe> createState() => _WheelWipeState();
}

class _WheelWipeState extends State<WheelWipe> with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(
          vsync: this,
          upperBound: WheelWipe.open,
          duration: Duration(milliseconds: WheelWipe.open.round()),
        )
        ..addListener(_tick)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) setState(() {});
        });

  /// What is still seen while the wheel closes.
  Widget? _before;

  /// Counts the times the screen has changed out of sight.
  int _changes = 0;

  @override
  void didUpdateWidget(WheelWipe old) {
    super.didUpdateWidget(old);
    if (old.part == widget.part || MediaQuery.disableAnimationsOf(context)) return;
    _before ??= old.child;
    Sfx.instance.play(Sound.wipe);
    _clock.forward(from: 0);
  }

  void _tick() {
    if (_before != null && _clock.value >= WheelWipe.comes) {
      setState(() {
        _before = null;
        _changes++;
      });
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // A new key: nothing is left of what was there before.
      KeyedSubtree(key: ValueKey(_changes), child: widget.softly(_before ?? widget.child)),
      if (_clock.isAnimating) _Wheel(_clock),
    ],
  );
}

class _Over extends StatefulWidget {
  const _Over({required this.onCovered, required this.onOpen});
  final VoidCallback onCovered;
  final VoidCallback onOpen;

  @override
  State<_Over> createState() => _OverState();
}

class _OverState extends State<_Over> with SingleTickerProviderStateMixin {
  late final _cues = Cues([(WheelWipe.comes.round(), widget.onCovered)]);
  late final AnimationController _clock =
      AnimationController(
          vsync: this,
          upperBound: WheelWipe.open,
          duration: Duration(milliseconds: WheelWipe.open.round()),
        )
        ..addListener(() => _cues.at(_clock.value))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onOpen();
        });

  @override
  void initState() {
    super.initState();
    _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Wheel(_clock);
}

/// Until it opens nobody can press what has already been pressed.
class _Wheel extends StatelessWidget {
  const _Wheel(this.clock);
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (_, child) => IgnorePointer(ignoring: clock.value > WheelWipe.opens, child: child),
    child: AbsorbPointer(child: _Iris(clock)),
  );
}

const _ink = Color(0xFF2A0F3A);

/// The slices of the wheel around a hole, and the word on them.
class _Iris extends StatelessWidget {
  const _Iris(this.clock);
  final Animation<double> clock;

  /// How far the wheel goes from the middle of the screen, and at [t] its hole.
  static double far(Size size) => size.center(Offset.zero).distance + 40;
  static double hole(Size size, double t) =>
      far(size) *
      (t < WheelWipe.covered ? 1 - span(t, 0, WheelWipe.covered, Curves.easeInOutQuad) : span(t, WheelWipe.opens, WheelWipe.open, Curves.easeInQuad));

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _SlicesPainter(clock),
    foregroundPainter: _RimPainter(clock),
    child: ClipPath(
      clipper: _HoleClipper(clock),
      child: Center(
        child: AnimatedBuilder(
          animation: clock,
          child: Image.asset(GameArt.logoWord, width: 270, errorBuilder: (_, _, _) => const SizedBox()),
          builder: (_, child) {
            final t = clock.value, there = span(t, WheelWipe.covered - 110, WheelWipe.covered + 60), gone = span(t, WheelWipe.opens, WheelWipe.open);
            return Opacity(
              opacity: span(there, 0, .3),
              child: Transform.rotate(
                angle: -.5 * (1 - there) + .3 * gone,
                child: Transform.scale(scale: .3 + .7 * Curves.easeOutBack.transform(there) + .5 * gone, child: child),
              ),
            );
          },
        ),
      ),
    ),
  );
}

/// The word is painted on the wheel: the hole goes through it when it opens.
class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper(this.clock) : super(reclip: clock);
  final Animation<double> clock;

  @override
  Path getClip(Size size) {
    final all = Path()..addRect(Offset.zero & size), hole = clock.value < WheelWipe.opens ? 0.0 : _Iris.hole(size, clock.value);
    if (hole > 0) {
      all
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: hole));
    }
    return all;
  }

  @override
  bool shouldReclip(_HoleClipper old) => old.clock != clock;
}

class _SlicesPainter extends CustomPainter {
  _SlicesPainter(this.clock) : super(repaint: clock);
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value, c = size.center(Offset.zero), far = _Iris.far(size), hole = _Iris.hole(size, t);
    const colors = WheelRing.colors;
    final slice = 2 * pi / colors.length, box = Rect.fromCircle(center: c, radius: (far + hole) / 2);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(-1.9 + 3.4 * t / WheelWipe.open)
      ..translate(-c.dx, -c.dy);
    for (final (i, color) in colors.indexed) {
      canvas.drawArc(
        box,
        i * slice,
        slice + .01,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = far - hole
          ..shader = RadialGradient(
            colors: [Color.lerp(color, Colors.white, .12)!, color, Color.lerp(color, Colors.black, .28)!],
            stops: const [0, .45, 1],
          ).createShader(Rect.fromCircle(center: c, radius: far)),
      );
    }
    for (var i = 0; i < colors.length; i++) {
      final way = Offset(cos(i * slice), sin(i * slice));
      for (final (wide, color) in const [(11.0, _ink), (5.5, AppColors.gold)]) {
        canvas.drawLine(
          c + way * hole,
          c + way * far,
          Paint()
            ..strokeWidth = wide
            ..color = color,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SlicesPainter old) => old.clock != clock;
}

/// The golden rim of the hole.
class _RimPainter extends CustomPainter {
  _RimPainter(this.clock) : super(repaint: clock);
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = _Iris.hole(size, clock.value);
    if (hole <= 0) return;
    for (final (wide, color) in const [(26.0, _ink), (19.0, Color(0xFFD9820F)), (13.0, AppColors.gold), (4.0, Color(0xFFFFF0B8))]) {
      canvas.drawCircle(
        size.center(Offset.zero),
        hole,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = min(wide, 2 * hole)
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.clock != clock;
}
