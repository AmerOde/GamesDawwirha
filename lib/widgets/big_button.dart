import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';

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
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final IconData? icon;
  final double height;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  bool _down = false;

  Color get _shade => Color.lerp(widget.color, Colors.black, .35)!;

  @override
  Widget build(BuildContext context) {
    const depth = 6.0;
    final enabled = widget.onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : .5,
      child: GestureDetector(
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
        child: SizedBox(
          height: widget.height + depth,
          child: Stack(
            children: [
              Positioned.fill(
                top: depth,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: _shade, borderRadius: BorderRadius.circular(22)),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                left: 0,
                right: 0,
                top: _down ? depth : 0,
                height: widget.height,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(widget.color, Colors.white, .18)!, widget.color],
                    ),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(widget.label, style: AppText.button.copyWith(color: widget.textColor)),
                        if (widget.icon != null) ...[const SizedBox(width: 10), Icon(widget.icon, color: widget.textColor, size: 26)],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
