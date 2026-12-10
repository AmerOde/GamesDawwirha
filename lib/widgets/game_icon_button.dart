import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';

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
    final enabled = widget.onPressed != null;
    final s = widget.size;
    final depth = s * .08;
    final radius = BorderRadius.circular(s * .3);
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
      child: SizedBox(
        width: s,
        height: s + depth,
        child: Stack(
          children: [
            Positioned.fill(
              top: depth,
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF8A5A12), borderRadius: radius),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 70),
              left: 0,
              right: 0,
              top: _down ? depth : 0,
              height: s,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: AppColors.gold, width: s * .05),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF5A3274), Color(0xFF3A1F55)],
                  ),
                  boxShadow: [BoxShadow(color: AppColors.gold.withValues(alpha: .18), blurRadius: 10)],
                ),
                child: Icon(widget.icon, color: AppColors.cream, size: s * .56),
              ),
            ),
          ],
        ),
      ),
    );
    if (!enabled) button = Opacity(opacity: .45, child: button);
    return widget.tooltip == null ? button : Tooltip(message: widget.tooltip!, child: button);
  }
}
