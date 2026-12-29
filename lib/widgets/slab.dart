import 'dart:math';

import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';

/// The colors of a [Slab]: its face at the upper edge and further down, the
/// side of it that is seen below, and what is written on it.
@immutable
class SlabLook {
  const SlabLook({required this.light, required this.face, required this.side, this.text = AppColors.cream});

  /// One in any color, such as that of a player.
  factory SlabLook.of(Color color, {Color? text}) => SlabLook(
    light: Color.lerp(color, Colors.white, .32)!,
    face: color,
    side: deep(color),
    text: text ?? (color.computeLuminance() > .3 ? AppColors.ink : AppColors.cream),
  );

  final Color light, face, side, text;

  static const violet = SlabLook(light: Color(0xFF7E55D3), face: Color(0xFF482594), side: Color(0xFF220D4C));

  /// For what lies further back: a plate at the top, a place that is empty.
  static const night = SlabLook(light: Color(0xFF4A2F7E), face: Color(0xFF2A164F), side: Color(0xFF14082B));
  static const paper = SlabLook(light: Color(0xFFFFFDF7), face: Color(0xFFFBE8C6), side: Color(0xFFC48E4E), text: AppColors.ink);
  static const gold = SlabLook(light: Color(0xFFFFEBA8), face: Color(0xFFFFBC2B), side: Color(0xFFA35A08), text: AppColors.ink);
  static const right = SlabLook(light: Color(0xFF4DF0C6), face: Color(0xFF13B58F), side: Color(0xFF065949), text: Colors.white);
  static const wrong = SlabLook(light: Color(0xFFFF8E94), face: Color(0xFFE93F52), side: Color(0xFF861126), text: Colors.white);

  /// Its light is off.
  static const off = SlabLook(light: Color(0xFF39275C), face: Color(0xFF271746), side: Color(0xFF150929), text: Color(0xFF8F7FB5));

  /// The same color in the shadow. Mixed with black it would be a muddy one.
  static Color deep(Color c, [double by = .5]) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness * by).clamp(0, 1)).toColor();
  }

  static SlabLook lerp(SlabLook a, SlabLook b, double t) => SlabLook(
    light: Color.lerp(a.light, b.light, t)!,
    face: Color.lerp(a.face, b.face, t)!,
    side: Color.lerp(a.side, b.side, t)!,
    text: Color.lerp(a.text, b.text, t)!,
  );

  @override
  bool operator ==(Object other) => other is SlabLook && other.light == light && other.face == face && other.side == side && other.text == text;

  @override
  int get hashCode => Object.hash(light, face, side, text);
}

/// What everything here that can be pressed or read is made of: a thick piece
/// with an ink line around it, light on its upper edge and its side in the
/// shadow. Its [depth] is a part of its height.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    this.look = SlabLook.violet,
    this.radius = 20,
    this.depth = 5,
    this.down = 0,
    this.rim,
    this.gloss = true,
    this.shadow = true,
    this.wide = 1.8,
    this.padding = EdgeInsets.zero,
    this.child,
  });
  final SlabLook look;
  final double radius, depth;

  /// How far it is pressed in: 0 to 1.
  final double down;

  /// The line of light around its face, when it is not white.
  final Color? rim;

  /// The light that lies on its upper half.
  final bool gloss;

  /// Whether it throws one.
  final bool shadow;

  /// How wide the [rim] is.
  final double wide;
  final EdgeInsetsGeometry padding;
  final Widget? child;

  /// The ink line around it.
  static const ink = Color(0xFF2A0F3A), line = 2.5;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SlabPainter(look: look, radius: radius, depth: depth, down: down, rim: rim, gloss: gloss, shadow: shadow, wide: wide),
    child: Padding(padding: EdgeInsets.fromLTRB(line, line + depth * down, line, line + depth * (1 - down)).add(padding), child: child),
  );
}

/// Paints a [Slab] over all of its box.
class SlabPainter extends CustomPainter {
  const SlabPainter({required this.look, this.radius = 20, this.depth = 5, this.down = 0, this.rim, this.gloss = true, this.shadow = true, this.wide = 1.8});
  final SlabLook look;
  final double radius, depth, down, wide;
  final Color? rim;
  final bool gloss, shadow;

  @override
  void paint(Canvas canvas, Size size) {
    const line = Slab.line;
    final top = depth * down, r = min(radius, (size.height - depth) / 2);
    final all = RRect.fromLTRBR(0, top, size.width, size.height, Radius.circular(r));
    final face = RRect.fromLTRBR(line, top + line, size.width - line, size.height - depth + top - line, Radius.circular(max(0, r - line)));
    if (shadow) canvas.drawRRect(all.shift(const Offset(0, 4)), Paint()..color = const Color(0x47000000));
    canvas
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        RRect.fromLTRBR(line, top + line + depth, size.width - line, size.height - line, Radius.circular(max(0, r - line))),
        Paint()..color = look.side,
      )
      ..drawRRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [look.light, look.face, Color.lerp(look.face, look.side, .22)!],
            stops: const [0, .62, 1],
          ).createShader(face.outerRect),
      );
    if (gloss) {
      final shine = Rect.fromLTRB(face.left + 5, face.top + 3, face.right - 5, face.top + face.height * .46);
      canvas.drawRRect(
        RRect.fromRectAndRadius(shine, Radius.circular(max(2, r - line - 4))),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: .24), Colors.white.withValues(alpha: .03)],
          ).createShader(shine),
      );
    }
    final edge = rim ?? Colors.white;
    canvas.drawRRect(
      face.deflate(wide / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = wide
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            edge.withValues(alpha: rim == null ? .62 : 1),
            edge.withValues(alpha: rim == null ? .12 : .55),
          ],
        ).createShader(face.outerRect),
    );
  }

  @override
  bool shouldRepaint(SlabPainter old) =>
      old.look != look ||
      old.radius != radius ||
      old.depth != depth ||
      old.down != down ||
      old.rim != rim ||
      old.gloss != gloss ||
      old.shadow != shadow ||
      old.wide != wide;
}

/// A [Slab] to press: it sinks under the finger.
class PressSlab extends StatefulWidget {
  const PressSlab({
    super.key,
    required this.onTap,
    this.look = SlabLook.violet,
    this.radius = 20,
    this.depth = 6,
    this.rim,
    this.gloss = true,
    this.padding = EdgeInsets.zero,
    this.quiet = false,
    required this.child,
  });

  /// Null when there is nothing to press now.
  final VoidCallback? onTap;
  final SlabLook look;
  final double radius, depth;
  final Color? rim;
  final bool gloss;
  final EdgeInsetsGeometry padding;

  /// Without the sound of a button: what it does has one of its own.
  final bool quiet;
  final Widget child;

  @override
  State<PressSlab> createState() => _PressSlabState();
}

class _PressSlabState extends State<PressSlab> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 60), reverseDuration: const Duration(milliseconds: 130));

  void _press(bool on) => on ? _c.forward() : _c.reverse();

  @override
  void didUpdateWidget(PressSlab old) {
    super.didUpdateWidget(old);
    if (widget.onTap == null) _press(false);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: on ? (_) => _press(true) : null,
      onTapCancel: on ? () => _press(false) : null,
      onTapUp: on ? (_) => _press(false) : null,
      onTap: on
          ? () {
              if (!widget.quiet) {
                Sfx.instance
                  ..play(Sound.pop)
                  ..tap();
              }
              widget.onTap!();
            }
          : null,
      child: TweenAnimationBuilder<SlabLook>(
        tween: SlabLookTween(end: widget.look),
        duration: const Duration(milliseconds: 220),
        child: widget.child,
        builder: (_, look, child) => AnimatedBuilder(
          animation: _c,
          child: child,
          builder: (_, child) => Slab(
            look: look,
            radius: widget.radius,
            depth: widget.depth,
            rim: widget.rim,
            gloss: widget.gloss,
            padding: widget.padding,
            down: _c.value,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Turns one look into another.
class SlabLookTween extends Tween<SlabLook> {
  SlabLookTween({super.begin, super.end});

  @override
  SlabLook lerp(double t) => SlabLook.lerp(begin!, end!, t);
}
