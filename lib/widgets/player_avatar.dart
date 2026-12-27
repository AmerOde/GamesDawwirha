import 'package:flutter/material.dart';

import '../core/theme.dart';

/// A player's emoji in a colored circle.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.emoji, required this.color, this.size = 56, this.glow = false, this.ring, this.avatar});

  final String emoji;

  /// A painted portrait that fills the circle in place of the emoji.
  final String? avatar;
  final Color color;
  final double size;
  final bool glow;

  /// Optional outer ring color (e.g. gold for the winner, team color).
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [Color.lerp(color, Colors.white, .35)!, color]),
        border: Border.all(color: ring ?? AppColors.cream, width: size > 90 ? 5 : (size < 28 ? 1.5 : 3)),
        boxShadow: glow ? [BoxShadow(color: (ring ?? color).withValues(alpha: .6), blurRadius: size * .3)] : null,
      ),
      alignment: Alignment.center,
      child: avatar == null
          ? FittedBox(
              child: Padding(
                padding: EdgeInsets.all(size * .14),
                child: Text(emoji, style: TextStyle(fontSize: size * .5)),
              ),
            )
          // The cut-out character sits on the player's color, feet cut by
          // the circle and room above the head.
          : ClipOval(
              child: SizedBox.square(
                dimension: size,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(size * .08, size * .1, size * .08, 0),
                  child: Image.asset(
                    avatar!,
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    cacheHeight: (size * MediaQuery.devicePixelRatioOf(context)).round(),
                    errorBuilder: (_, _, _) => Text(emoji, style: TextStyle(fontSize: size * .5)),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Small rounded label used in top bars.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.text, this.color = Colors.white24, this.picture});
  final String text;
  final Color color;

  /// Something round at the start, [pictureSize] across.
  final Widget? picture;
  static const pictureSize = 28.0;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: AppText.small.copyWith(color: AppColors.cream, fontSize: 16));
    return Container(
      padding: picture == null ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8) : const EdgeInsetsDirectional.fromSTEB(4, 4, 14, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: 2),
      ),
      child: picture == null ? label : Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [picture!, label]),
    );
  }
}
