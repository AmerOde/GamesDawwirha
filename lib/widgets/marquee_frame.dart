import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'sprite.dart';
import 'still_paint.dart';

/// A golden frame with bulbs that run around it, like the sign over a show.
class MarqueeFrame extends StatefulWidget {
  const MarqueeFrame({super.key, required this.child, this.band = 14, this.radius = 24});
  final Widget child;

  /// How wide the gold is, and how round its corners are on the outside.
  final double band, radius;

  @override
  State<MarqueeFrame> createState() => _MarqueeFrameState();
}

class _MarqueeFrameState extends State<MarqueeFrame> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inside = BorderRadius.circular(max(0, widget.radius - widget.band));
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        StillPaint(
          painter: _GoldPainter(widget.band, widget.radius),
          child: Padding(
            padding: EdgeInsets.all(widget.band),
            child: ClipRRect(borderRadius: inside, child: widget.child),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(child: CustomPaint(painter: _BulbsPainter(_c, widget.band, widget.radius))),
          ),
        ),
      ],
    );
  }
}

const _line = Color(0xFF3A1206), _light = Color(0xFFFFF0B8), _dark = Color(0xFFE0850F);

class _GoldPainter extends StillPainter {
  const _GoldPainter(this.band, this.radius);
  final double band, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size, frame = RRect.fromRectAndRadius(box, Radius.circular(radius));
    canvas
      ..drawRRect(
        frame.shift(const Offset(0, 7)),
        Paint()
          ..color = Colors.black.withValues(alpha: .5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawRRect(frame, Paint()..color = _line)
      ..drawRRect(
        frame.deflate(2.5),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_light, AppColors.gold, _dark, AppColors.gold, _dark],
            stops: [0, .22, .52, .78, 1],
          ).createShader(box),
      )
      // The light on its upper edge, and the groove around the picture.
      ..drawRRect(
        frame.deflate(3.6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = Colors.white.withValues(alpha: .55),
      )
      ..drawRRect(frame.deflate(band - 2.5), Paint()..color = _line);
  }

  @override
  Object get traits => (band, radius);

  @override
  double over(Size size) => 40;
}

class _BulbsPainter extends CustomPainter {
  _BulbsPainter(this.time, this.band, this.radius) : super(repaint: time);
  final Animation<double> time;
  final double band, radius;

  /// The bulbs, for a frame of this size.
  List<Offset> _places = const [];
  Size? _for;

  List<Offset> _along(Size size) {
    if (_for == size) return _places;
    _for = size;
    final way = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(band / 2);
    final ui.PathMetric around = (Path()..addRRect(way)).computeMetrics().first;
    // In threes, as they rest in turns.
    final n = (around.length / 22 / 3).round() * 3;
    return _places = [for (var i = 0; i < n; i++) around.getTangentForOffset(i * around.length / n)!.position];
  }

  /// For a frame that is [_wide] wide: a bulb that is off, its light when it is
  /// on, and the light around that.
  static const _wide = 13.0, _bulb = _wide * .23, _far = _wide * .95;
  static final _off = Sprite(
    side: 12,
    sharp: 3,
    draw: (canvas) => canvas
      ..drawCircle(Offset.zero, _bulb + 1.2, Paint()..color = _line)
      ..drawCircle(Offset.zero, _bulb, Paint()..color = const Color(0xFF9A4B08)),
  );
  static final _on = Sprite(side: 12, sharp: 3, draw: (canvas) => canvas.drawCircle(Offset.zero, _bulb, Paint()..color = const Color(0xFFFFF1C4)));
  static final _halo = Sprite(
    side: 2 * _far + 2,
    sharp: 3,
    blend: BlendMode.plus,
    draw: (canvas) => canvas.drawCircle(
      Offset.zero,
      _far,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF6D0), Color(0xB0FFCB55), Color(0x38FF9A2A), Color(0x00FF9A2A)],
          stops: [.16, .34, .62, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: _far)),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final all = _along(size), big = band / _wide, still = !time.isAnimating;
    (Offset, double, double) lit(int i) =>
        (all[i], big, still ? 1.0 : 1 - .85 * Curves.easeInOut.transform((1.6 * cos(2 * pi * (i / 3 - time.value)) - .5).clamp(0.0, 1.0)));
    _off.paint(canvas, all.length, (i) => (all[i], big, 1));
    _on.paint(canvas, all.length, lit);
    _halo.paint(canvas, all.length, lit);
  }

  @override
  bool shouldRepaint(_BulbsPainter old) => old.band != band || old.radius != radius;
}
