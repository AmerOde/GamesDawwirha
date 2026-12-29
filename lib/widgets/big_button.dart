import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'juice.dart';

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

  static const _ink = Color(0xFF2A0F3A), _line = 2.5;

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
              // An ink line around all of it, as around everything painted here.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                left: 0,
                right: 0,
                top: _down ? depth : 0,
                bottom: 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(color: _ink, borderRadius: BorderRadius.all(Radius.circular(24))),
                ),
              ),
              Positioned(
                left: _line,
                right: _line,
                top: depth + _line,
                bottom: _line,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: _shade, borderRadius: BorderRadius.circular(22)),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 70),
                left: _line,
                right: _line,
                top: (_down ? depth : 0) + _line,
                height: widget.height - 2 * _line,
                child: ShineSweep(
                  enabled: widget.shine && enabled,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color.lerp(widget.color, Colors.white, .24)!, widget.color, Color.lerp(widget.color, _shade, .22)!],
                        stops: const [0, .55, 1],
                      ),
                      border: Border.all(color: Color.lerp(widget.color, Colors.white, .5)!, width: 1.8),
                    ),
                    child: Stack(
                      children: [
                        // Glossy highlight across the top, like a candy button.
                        Positioned(
                          left: 10,
                          right: 10,
                          top: 4,
                          height: widget.height * .42,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.white.withValues(alpha: .3), Colors.white.withValues(alpha: 0)],
                              ),
                            ),
                          ),
                        ),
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
                                  border: Border.all(color: _ink, width: 2),
                                ),
                                child: Image.asset(art, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                              ),
                            ),
                          ),
                        Center(
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(start: widget.art == null ? 10 : widget.height * 1.3, end: 10),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (widget.sign case final sign?) ...[
                                    Image.asset(sign, height: widget.height * .62, filterQuality: FilterQuality.medium),
                                    const SizedBox(width: 9),
                                  ],
                                  Text(
                                    widget.label,
                                    style: widget.title
                                        ? AppText.logo.copyWith(
                                            fontSize: 33,
                                            height: 1.2,
                                            color: widget.textColor,
                                            shadows: [Shadow(color: _shade, offset: const Offset(0, 2.5))],
                                          )
                                        : AppText.button.copyWith(color: widget.textColor),
                                  ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
