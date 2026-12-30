import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../../widgets/tokens.dart';

/// A place on a [Trail]: a level, and how it went.
@immutable
class TrailStop {
  const TrailStop({
    required this.number,
    required this.title,
    required this.note,
    required this.stars,
    required this.open,
    this.boss = false,
    this.chest = false,
    this.guard,
  });
  final int number, stars;
  final String title, note;
  final bool open;

  /// The last of a chapter, and a red one.
  final bool boss;

  /// A chest stands there that has not been opened.
  final bool chest;

  /// The picture of who, or what, is waiting there.
  final String? guard;
}

/// The levels of a game as a path that winds down the screen, with footsteps
/// from one to the next. Those that have been taken are golden.
class Trail extends StatefulWidget {
  const Trail({super.key, required this.stops, required this.color, required this.onTap});
  final List<TrailStop> stops;

  /// Of the medals that are open.
  final Color color;
  final void Function(int i) onTap;

  @override
  State<Trail> createState() => _TrailState();
}

class _TrailState extends State<Trail> {
  static const _medal = 84.0, _least = 122.0;

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  /// The next one to play: open, and nothing earned there yet.
  int get _next => widget.stops.indexWhere((s) => s.open && s.stars == 0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final Trail(:stops, :color, :onTap) = widget;
      final step = max(_least, min(170.0, box.maxHeight / max(1, stops.length)));
      final wide = box.maxWidth, next = _next;
      // From side to side, the first one on the right.
      Offset at(int i) => Offset(i.isEven ? wide - _medal / 2 - 6 : _medal / 2 + 6, step * (i + .5) - 8);
      // It opens where the player is, or at the end when all of it is behind them.
      final here = next >= 0 ? next : (stops.last.stars > 0 ? stops.length - 1 : 0), high = max(step * stops.length + 10, box.maxHeight);
      _scroll ??= ScrollController(initialScrollOffset: (at(here).dy - box.maxHeight * .5).clamp(0, high - box.maxHeight));
      return SingleChildScrollView(
        controller: _scroll,
        child: SizedBox(
          height: high,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _StepsPainter([for (var i = 0; i < stops.length; i++) at(i)], [for (final s in stops.skip(1)) s.open])),
              ),
              for (final (i, stop) in stops.indexed)
                Positioned(
                  top: at(i).dy - step / 2 + 8,
                  height: step,
                  left: 0,
                  right: 0,
                  child: _Stop(stop, color: color, medal: _medal, medalFirst: i.isEven, here: i == next, onTap: () => onTap(i))
                      .animate(delay: (90 * (i - here).abs()).ms)
                      .fadeIn(duration: 200.ms)
                      .scale(begin: const Offset(.7, .7), curve: Curves.easeOutBack, duration: 420.ms),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _Stop extends StatelessWidget {
  const _Stop(this.stop, {required this.color, required this.medal, required this.medalFirst, required this.here, required this.onTap});
  final TrailStop stop;
  final Color color;
  final double medal;
  final bool medalFirst, here;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final open = stop.open, color = stop.boss ? const Color(0xFFC4314F) : this.color;
    Widget coin = open
        ? Medal.text(
            '${stop.number}',
            size: medal,
            core: SlabLook.of(color, text: Colors.white),
          )
        : Medal.icon(
            Icons.lock_rounded,
            size: medal - 8,
            look: const SlabLook(light: Color(0xFF8E80B4), face: Color(0xFF5B4B86), side: Color(0xFF2C2050)),
            core: SlabLook.off,
          );
    if (here) coin = coin.restless((a) => a.scaleXY(begin: 1, end: 1.09, duration: 650.ms, curve: Curves.easeInOut));
    final plate = PressSlab(
      look: open ? SlabLook.violet : SlabLook.off,
      radius: 18,
      depth: 5,
      rim: here ? AppColors.gold : null,
      onTap: onTap,
      quiet: true,
      padding: EdgeInsetsDirectional.fromSTEB(medalFirst ? medal / 2 + 10 : 14, 7, medalFirst ? 14 : medal / 2 + 10, 7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: medalFirst ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(stop.title, style: AppText.big.copyWith(fontSize: 23, height: 1.3, color: open ? AppColors.cream : SlabLook.off.text)),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(stop.note, style: AppText.small.copyWith(fontSize: 14, color: open ? AppColors.sand : SlabLook.off.text)),
          ),
        ],
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      alignment: medalFirst ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      children: [
        if (stop.guard case final guard?)
          PositionedDirectional(
            end: medalFirst ? 0 : null,
            start: medalFirst ? null : 0,
            top: -14,
            bottom: 34,
            child: IgnorePointer(child: ArtImage(guard, height: 110)),
          ),
        Padding(
          padding: EdgeInsetsDirectional.only(start: medalFirst ? medal / 2 + 6 : 0, end: medalFirst ? 0 : medal / 2 + 6),
          child: FractionallySizedBox(
            widthFactor: .84,
            alignment: medalFirst ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
            child: plate,
          ),
        ),
        IgnorePointer(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: SizedBox(
              width: medal,
              height: medal + 26,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  coin,
                  if (stop.chest) PositionedDirectional(top: -2, end: -14, child: ArtImage(GameArt.chest, height: open ? 40 : 34)),
                  if (open) Positioned(bottom: -4, child: TokenRow(Token.star, stop.stars, size: 25, arch: -7, gap: 1)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Footsteps along the way between the stops.
class _StepsPainter extends CustomPainter {
  const _StepsPainter(this.stops, this.taken);
  final List<Offset> stops;

  /// Whether the way to the second stop, the third… is open.
  final List<bool> taken;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 1; i < stops.length; i++) {
      final a = stops[i - 1], b = stops[i];
      final way = Path()
        ..moveTo(a.dx, a.dy + 40)
        ..cubicTo(a.dx, (a.dy + b.dy) / 2 + 18, b.dx, (a.dy + b.dy) / 2 - 18, b.dx, b.dy - 46);
      final steps = Path();
      for (final m in way.computeMetrics()) {
        var left = false;
        for (var d = 12.0; d < m.length - 4; d += 17, left = !left) {
          final t = m.getTangentForOffset(d)!;
          final to = t.vector / t.vector.distance, across = Offset(-to.dy, to.dx) * (left ? 6.5 : -6.5);
          _foot(steps, t.position + across, atan2(to.dy, to.dx));
        }
      }
      canvas
        ..drawPath(steps.shift(const Offset(0, 2)), Paint()..color = const Color(0x59000000))
        ..drawPath(steps, Paint()..color = taken[i - 1] ? AppColors.gold : const Color(0x73CDBBEE));
    }
  }

  /// The sole and the heel of a shoe that goes to [angle].
  void _foot(Path path, Offset at, double angle) {
    final shoe = Path()
      ..addOval(Rect.fromCenter(center: const Offset(2.6, 0), width: 10, height: 6.4))
      ..addOval(Rect.fromCenter(center: const Offset(-5.4, 0), width: 5, height: 5));
    path.addPath(shoe, at, matrix4: Matrix4.rotationZ(angle).storage);
  }

  @override
  bool shouldRepaint(_StepsPainter old) => old.stops.length != stops.length || old.stops.last != stops.last || old.taken.join() != taken.join();
}
