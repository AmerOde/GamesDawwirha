import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'still_paint.dart';

/// A square, gold-rimmed icon button (back, home, share, …) that sinks when pressed.
class GameIconButton extends StatefulWidget {
  const GameIconButton({super.key, required this.icon, required this.onPressed, this.tooltip, this.size = 50});

  /// The header "back" button. In RTL the arrow points right.
  factory GameIconButton.back(BuildContext context, {Key? key}) =>
      GameIconButton(key: key, icon: Icons.arrow_back_rounded, tooltip: 'رجوع', onPressed: () => Navigator.of(context).maybePop());

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  State<GameIconButton> createState() => _GameIconButtonState();
}

class _GameIconButtonState extends State<GameIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null, s = widget.size, depth = s * _IconButtonPainter.thick;
    Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled
          ? (_) {
              setState(() => _down = false);
              Sfx.instance
                ..play(Sound.pop)
                ..tap();
              widget.onPressed!();
            }
          : null,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _down ? 1 : 0),
        duration: const Duration(milliseconds: 70),
        builder: (_, down, child) => StillPaint(
          painter: _IconButtonPainter(down),
          child: Padding(
            padding: EdgeInsets.only(top: depth * down, bottom: depth * (1 - down)),
            child: child,
          ),
        ),
        child: SizedBox.square(
          dimension: s,
          child: Icon(widget.icon, color: AppColors.cream, size: s * .56),
        ),
      ),
    );
    if (!enabled) button = Opacity(opacity: .45, child: button);
    if (widget.tooltip != null) button = Tooltip(message: widget.tooltip!, child: button);
    // Read out by itself: beside nothing but a title, the two became one button.
    return Semantics(container: true, button: true, enabled: enabled, child: button);
  }
}

/// The button itself, pressed [down] or not, 0 to 1.
class _IconButtonPainter extends StillPainter {
  const _IconButtonPainter(this.down);
  final double down;

  /// How far its side sticks out below, for each unit of its width.
  static const thick = .08;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, corner = Radius.circular(s * .3), edge = s * .05, box = Offset(0, s * thick * down) & Size.square(s);
    final face = RRect.fromRectAndRadius(box, corner);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(Offset(0, s * thick) & Size.square(s), corner), Paint()..color = const Color(0xFF8A5A12))
      ..drawRRect(face, const BoxShadow(color: Color(0x2EFFC83D), blurRadius: 10).toPaint())
      ..drawRRect(
        face,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5A3274), Color(0xFF3A1F55)],
          ).createShader(box),
      )
      ..drawRRect(
        face.deflate(edge / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge
          ..color = AppColors.gold,
      );
  }

  @override
  Object get traits => down;

  @override
  double over(Size size) => 20;
}
