import 'package:flutter/material.dart';

import '../core/theme.dart';

/// A player's portrait as it was cut out, big and without a circle around it.
/// It is [high], and cut off straight under the shoulders: it is made to stand
/// on something, such as a [GoldLedge].
class PlayerBust extends StatelessWidget {
  const PlayerBust({super.key, required this.emoji, this.avatar, required this.high, this.flip = false, this.shade});

  final String emoji;
  final String? avatar;
  final double high;

  /// The portraits look to the right. Flipped, they look to the left.
  final bool flip;

  /// Nothing but their outline, filled with this color.
  final Color? shade;

  /// How much of a portrait there is to see: below that are the corners that
  /// the circle it was painted in has left.
  static const _seen = .87;

  @override
  Widget build(BuildContext context) {
    // No wider than there is room for it.
    Widget face = Align(
      alignment: Alignment.bottomCenter,
      child: SizedBox(
        height: high * .92,
        child: FittedBox(
          alignment: Alignment.bottomCenter,
          child: Text(emoji, style: const TextStyle(fontSize: 100, height: 1.15)),
        ),
      ),
    );
    if (shade case final shade?) {
      face = ColorFiltered(colorFilter: ColorFilter.mode(shade, BlendMode.srcIn), child: face);
    }
    return SizedBox(
      height: high,
      child: avatar == null
          ? face
          : Transform.flip(
              flipX: flip,
              child: ClipRect(
                // Straight at the bottom, and nowhere else.
                clipper: const _Straight(),
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  maxWidth: double.infinity,
                  maxHeight: high / _seen,
                  // As big as the file is: here it is seen in full.
                  child: Image.asset(
                    avatar!,
                    height: high / _seen,
                    color: shade,
                    colorBlendMode: shade == null ? null : BlendMode.srcIn,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => face,
                  ),
                ),
              ),
            ),
    );
  }
}

class _Straight extends CustomClipper<Rect> {
  const _Straight();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-size.width, -size.height, size.width * 2, size.height);

  @override
  bool shouldReclip(_Straight old) => false;
}

/// The golden edge that someone stands on, all over its width.
class GoldLedge extends StatelessWidget {
  const GoldLedge({super.key});
  static const thick = 14.0;

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: thick,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.gold,
        borderRadius: BorderRadius.all(Radius.circular(thick / 2)),
        border: Border.fromBorderSide(BorderSide(color: Color(0xFF2A0F3A), width: 3.5)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFEBA8), AppColors.gold, Color(0xFFE08A12)],
          stops: [.25, .5, .8],
        ),
        boxShadow: [BoxShadow(color: Color(0x66000000), offset: Offset(0, 5), blurRadius: 6)],
      ),
    ),
  );
}
