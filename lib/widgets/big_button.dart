import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'juice.dart';
import 'slab.dart';
import 'still_paint.dart';

/// A chunky "3D" button that sinks when pressed, with a click and a tap haptic.
class BigButton extends StatefulWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.orange,
    this.textColor = Colors.white,
    this.icon,
    this.height = 68,
    this.shine = false,
    this.title = false,
    this.art,
    this.sign,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final IconData? icon;
  final double height;

  /// A band of light crosses the button now and then: for the one main
  /// action on a screen.
  final bool shine;

  /// Its label in the letters of a title.
  final bool title;

  /// A picture of what it leads to, at its start.
  final String? art;

  /// Something painted before the label, where an [icon] would be too plain.
  final String? sign;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  bool _down = false;

  static const _line = Slab.line, _depth = 6.0;

  @override
  Widget build(BuildContext context) {
    final BigButton(:color, :textColor, :height, :onPressed) = widget;
    final enabled = onPressed != null;
    final button = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              Sfx.instance
                ..play(Sound.pop)
                ..tap();
              onPressed();
            }
          : null,
      child: SizedBox(
        height: height + _depth,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: _down ? 1 : 0),
          duration: const Duration(milliseconds: 70),
          builder: (_, down, child) => StillPaint(
            painter: _ButtonPainter(color, down),
            child: Padding(padding: EdgeInsets.fromLTRB(_line, _line + _depth * down, _line, _line + _depth * (1 - down)), child: child),
          ),
          child: ShineSweep(
            enabled: widget.shine && enabled,
            radius: _ButtonPainter.round,
            child: Stack(
              children: [
                if (widget.art case final art?)
                  PositionedDirectional(
                    start: 5,
                    top: 5,
                    bottom: 5,
                    child: AspectRatio(
                      aspectRatio: 1.3,
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
                        foregroundDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Slab.ink, width: 2),
                        ),
                        child: Image.asset(art, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                      ),
                    ),
                  ),
                Center(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(start: widget.art == null ? 10 : height * 1.3, end: 10),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.sign case final sign?) ...[
                            Image.asset(sign, height: height * .62, filterQuality: FilterQuality.medium),
                            const SizedBox(width: 9),
                          ],
                          Text(
                            widget.label,
                            style: widget.title
                                ? AppText.logo.copyWith(
                                    fontSize: 33,
                                    height: 1.2,
                                    color: textColor,
                                    shadows: [Shadow(color: _ButtonPainter.shade(color), offset: const Offset(0, 2.5))],
                                  )
                                : AppText.button.copyWith(color: textColor),
                          ),
                          if (widget.icon != null) ...[const SizedBox(width: 10), Icon(widget.icon, color: textColor, size: 26)],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Opacity(opacity: enabled ? 1 : .5, child: button);
  }
}

/// The button itself, pressed [down] or not, 0 to 1.
class _ButtonPainter extends StillPainter {
  const _ButtonPainter(this.color, this.down);
  final Color color;
  final double down;

  /// Of the corners of its face.
  static const round = 22.0;

  static Color shade(Color color) => Color.lerp(color, Colors.black, .35)!;

  @override
  void paint(Canvas canvas, Size size) {
    const line = Slab.line, depth = _BigButtonState._depth;
    final top = depth * down, side = shade(color);
    final face = RRect.fromLTRBR(line, top + line, size.width - line, size.height - depth + top - line, const Radius.circular(round));
    final gloss = Rect.fromLTRB(face.left + 10, face.top + 4, face.right - 10, face.top + 4 + (size.height - depth) * .42);
    canvas
      // An ink line around all of it, as around everything painted here.
      ..drawRRect(RRect.fromLTRBR(0, top, size.width, size.height, const Radius.circular(24)), Paint()..color = Slab.ink)
      ..drawRRect(RRect.fromLTRBR(line, depth + line, size.width - line, size.height - line, const Radius.circular(round)), Paint()..color = side)
      ..drawRRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, .24)!, color, Color.lerp(color, side, .22)!],
            stops: const [0, .55, 1],
          ).createShader(face.outerRect),
      )
      ..drawRRect(
        face.deflate(.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = Color.lerp(color, Colors.white, .5)!,
      )
      // Glossy across the top, like a candy.
      ..drawRRect(
        RRect.fromRectAndRadius(gloss, const Radius.circular(18)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: .3), Colors.white.withValues(alpha: 0)],
          ).createShader(gloss),
      );
  }

  @override
  Object get traits => (color, down);

  @override
  double over(Size size) => 1;
}
