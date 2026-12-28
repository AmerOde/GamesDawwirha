import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'cover_picture.dart';
import 'fit.dart';
import 'juice.dart';
import 'marquee_frame.dart';
import 'show_time.dart';
import 'show_title.dart';

/// What a round begins with: its big picture in a frame of bulbs flies onto
/// the wall, and then its name is hammered on the lower edge.
class RoundPoster extends StatefulWidget {
  const RoundPoster({super.key, required this.title, this.cover, this.art, required this.emoji, this.rays = AppColors.gold});
  final String title;

  /// The picture, as [CoverPicture] takes it.
  final String? cover, art;
  final String emoji;
  final Color rays;

  /// When the picture hits the wall and when its name is on it, in
  /// milliseconds: what else is on the screen comes after that.
  static const lands = 620, named = 1040;

  @override
  State<RoundPoster> createState() => _RoundPosterState();
}

class _RoundPosterState extends State<RoundPoster> with TickerProviderStateMixin {
  static const _band = 13.0, _all = 1900;

  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _all),
  )..addListener(() => _cues.at(_t));

  /// The picture is never quite still: it comes a bit closer and goes back.
  late final _drift = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  final _cues = Cues([
    (
      RoundPoster.lands,
      () => Sfx.instance
        ..play(Sound.slam)
        ..heavy(),
    ),
    (
      RoundPoster.named,
      () => Sfx.instance
        ..play(Sound.stamp)
        ..medium(),
    ),
  ]);

  double get _t => _c.value * _all;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _cues.skipTo(double.infinity);
      _c.value = 1;
    } else {
      _c.forward();
      _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // By the phone, not by the room it gets: [Middle] gives what is too tall
    // more and more of that.
    final wide = min(MediaQuery.sizeOf(context).width - 56, fitted(context, 300, 396)), high = (wide - 2 * _band) / 1.5 + 2 * _band;
    // The name: as high as this, and half of that under the frame.
    final letters = wide * .185, name = letters * 1.34;
    return SizedBox(
      width: wide,
      height: high + name * .5,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: Rect.fromCircle(center: Offset(wide / 2, high / 2), radius: wide * .82),
            child: AnimatedBuilder(
              animation: _c,
              child: SunRays(size: wide * 1.64, color: widget.rays, rays: 16),
              builder: (_, child) {
                final out = span(_t, RoundPoster.lands, RoundPoster.lands + 520, Curves.easeOutCubic);
                return Opacity(
                  opacity: out,
                  child: Transform.scale(scale: .45 + .55 * out, child: child),
                );
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: high,
            child: CustomPaint(painter: _SparksPainter(_c, _all, RoundPoster.lands)),
          ),
          Positioned(left: 0, right: 0, top: 0, height: high, child: _picture()),
          // Past the frame on both sides, where a long name needs it.
          Positioned(left: -16, right: -16, bottom: 0, height: name, child: _name(letters)),
        ],
      ),
    );
  }

  Widget _picture() => AnimatedBuilder(
    animation: _c,
    child: MarqueeFrame(
      band: _band,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Until the picture has been read.
          const ColoredBox(color: Color(0xFF2C1766)),
          ShineSweep(
            every: const Duration(milliseconds: 4600),
            child: ScaleTransition(
              scale: Tween(begin: 1.0, end: 1.07).animate(CurvedAnimation(parent: _drift, curve: Curves.easeInOut)),
              child: CoverPicture(widget.cover, emoji: widget.emoji, art: widget.art),
            ),
          ),
          // The flash of the blow.
          AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final light = _t < RoundPoster.lands ? 0.0 : .85 * (1 - span(_t, RoundPoster.lands, RoundPoster.lands + 300, Curves.easeOut));
              return light == 0 ? const SizedBox.shrink() : ColoredBox(color: Colors.white.withValues(alpha: light));
            },
          ),
        ],
      ),
    ),
    builder: (_, child) {
      // The screen before this one is gone first.
      final far = 1 - span(_t, 270, RoundPoster.lands, Curves.easeInCubic);
      final blow = swing(_t, RoundPoster.lands, fast: 30, calm: 8), nail = swing(_t, RoundPoster.named, fast: 36, calm: 11);
      return Opacity(
        opacity: span(_t, 250, 380),
        child: Transform.translate(
          offset: Offset(0, -90 * far + 6 * nail),
          child: Transform.rotate(
            angle: -.2 * far + .024 * blow,
            child: Transform.scale(scale: 1 + 1.25 * far - .035 * blow, child: child),
          ),
        ),
      );
    },
  );

  Widget _name(double letters) => AnimatedBuilder(
    animation: _c,
    child: Center(child: ShowTitle(widget.title, size: letters)),
    builder: (_, child) {
      final down = span(_t, RoundPoster.named - 190, RoundPoster.named), hit = swing(_t, RoundPoster.named, fast: 34, calm: 10);
      return Opacity(
        opacity: span(down, 0, .5),
        child: Transform.scale(scale: 1 + 1.7 * (1 - Curves.easeIn.transform(down)) - .07 * hit, child: child),
      );
    },
  );
}

/// The sparks that fly out from behind the frame when it hits the wall.
class _SparksPainter extends CustomPainter {
  _SparksPainter(this.time, this.all, this.at) : super(repaint: time);
  final Animation<double> time;

  /// How long [time] is, and when the blow comes, in milliseconds.
  final int all, at;

  static const _colors = [AppColors.gold, AppColors.cream, AppColors.orange];

  @override
  void paint(Canvas canvas, Size size) {
    final t = span(time.value * all, at, at + 640);
    if (t <= 0 || t >= 1) return;
    final r = Random(5), mid = size.center(Offset.zero), go = Curves.easeOutCubic.transform(t);
    final line = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 30; i++) {
      final way = Offset.fromDirection((i + r.nextDouble()) / 30 * 2 * pi);
      // From the edge of the frame on.
      final edge = min(size.width / 2 / way.dx.abs(), size.height / 2 / way.dy.abs()), far = edge * .92 + (34 + r.nextDouble() * 74) * go;
      final tip = mid + way * far + Offset(0, 26 * t * t), long = (7 + r.nextDouble() * 15) * (1 - t);
      canvas.drawLine(
        tip,
        tip - way * long,
        line
          ..color = _colors[i % _colors.length].withValues(alpha: 1 - t * t)
          ..strokeWidth = 2 + r.nextDouble() * 3.5 * (1 - t),
      );
    }
  }

  @override
  bool shouldRepaint(_SparksPainter old) => old.time != time;
}
