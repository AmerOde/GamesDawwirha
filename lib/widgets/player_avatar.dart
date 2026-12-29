import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'art_image.dart';
import 'juice.dart';
import 'medal.dart';
import 'slab.dart';
import 'still_paint.dart';

/// A player's emoji in a colored circle.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.emoji, required this.color, this.size = 56, this.ring, this.avatar});

  final String emoji;

  /// A painted portrait that fills the circle in place of the emoji.
  final String? avatar;
  final Color color;
  final double size;

  /// Optional outer ring color (e.g. gold for the winner, team color).
  final Color? ring;

  /// How much of the circle's height the portrait takes.
  static const _high = .9;

  /// The portrait in a circle of this [size].
  static ImageProvider picture(BuildContext context, String avatar, double size) => artFor(context, avatar, high: size * _high);

  @override
  Widget build(BuildContext context) {
    final edge = size > 90 ? 5.0 : (size < 28 ? 1.5 : 3.0);
    return StillPaint(
      painter: _DiscPainter(color, ring ?? AppColors.cream, edge),
      child: SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(edge),
          child: Center(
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
                        padding: EdgeInsets.fromLTRB(size * .08, size * (1 - _high), size * .08, 0),
                        child: SoftImage(
                          picture(context, avatar!, size),
                          width: size,
                          height: size,
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                          instead: Text(emoji, style: TextStyle(fontSize: size * .5)),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The disc in the [color] of a player that their portrait is on, with an
/// [edge] around it.
class _DiscPainter extends StillPainter {
  const _DiscPainter(this.color, this.ring, this.edge);
  final Color color, ring;
  final double edge;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero), r = size.shortestSide / 2, big = r > 45;
    // The ink line around it, a little thicker below.
    if (r >= 14) canvas.drawCircle(at + Offset(0, big ? 2 : 1), r + (big ? 3 : 1.6), Paint()..color = Slab.ink);
    canvas
      ..drawCircle(
        at,
        r,
        Paint()..shader = RadialGradient(colors: [Color.lerp(color, Colors.white, .35)!, color]).createShader(Rect.fromCircle(center: at, radius: r)),
      )
      ..drawCircle(
        at,
        r - edge / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge
          ..color = ring,
      );
  }

  @override
  Object get traits => (color, ring, edge);
}

/// A player's portrait in a golden case, with their own color shining out from
/// behind it: for when it is all about them.
class PortraitMedal extends StatelessWidget {
  const PortraitMedal({super.key, required this.emoji, this.avatar, required this.color, this.size = 150, this.rays = 2.15});
  final String emoji;
  final String? avatar;
  final Color color;
  final double size;

  /// How far the light shines, in times of its [size]. At 0 there is none.
  final double rays;

  static const _face = .79;

  /// The portrait in a case of this [size].
  static ImageProvider picture(BuildContext context, String avatar, double size) => PlayerAvatar.picture(context, avatar, size * _face);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (rays > 0)
          Positioned.fill(
            child: OverflowBox(
              maxWidth: size * rays,
              maxHeight: size * rays,
              child: SunRays(size: size * rays, color: color),
            ),
          ),
        Medal(size: size, core: SlabLook.of(color)),
        Padding(
          padding: EdgeInsets.only(bottom: size * .065),
          child: PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: size * _face),
        ),
      ],
    ),
  );
}

/// A small plate with a few words on it, used in top bars.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.text, this.color = plain, this.picture});
  final String text;

  /// The light around it.
  final Color color;
  static const plain = Colors.white24;

  /// Something round at the start, [pictureSize] across.
  final Widget? picture;
  static const pictureSize = 28.0;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: AppText.small.copyWith(color: AppColors.cream, fontSize: 16));
    return Slab(
      look: SlabLook.night,
      radius: 18,
      depth: 3,
      rim: color == plain ? null : color,
      padding: picture == null ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5) : const EdgeInsetsDirectional.fromSTEB(4, 1, 12, 1),
      child: picture == null ? label : Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [picture!, label]),
    );
  }
}
