import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'player_avatar.dart';
import 'slab.dart';
import 'still_paint.dart';

/// Someone's plate: their portrait, a little bigger than the plate is high,
/// the name and, with a [score], their points in gold.
class NamePlate extends StatelessWidget {
  const NamePlate({
    super.key,
    required this.emoji,
    this.avatar,
    required this.name,
    required this.color,
    this.score,
    this.won = false,
    this.rim,
    this.ring,
    this.high = 36,
    this.look = SlabLook.night,
  });

  final String emoji, name;
  final String? avatar;
  final Color color;
  final int? score;

  /// The [score] is what they just got: with a plus.
  final bool won;

  /// The light around the plate, when it is not in [color], and the ring
  /// around the portrait, when it is not a cream one.
  final Color? rim, ring;

  /// How high the plate is. The portrait takes [over] more.
  final double high;
  final SlabLook look;

  static const over = 10.0;

  @override
  Widget build(BuildContext context) {
    final face = high + over;
    return SizedBox(
      height: face,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.only(start: face * .4),
            child: Slab(
              look: look,
              radius: high / 2,
              depth: 3,
              rim: rim ?? color,
              padding: EdgeInsetsDirectional.only(start: face * .6 + 2, end: score == null ? high * .4 : 4),
              child: SizedBox(
                height: high - 3 - 2 * Slab.line,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 7,
                  children: [
                    Text(
                      name,
                      style: AppText.big.copyWith(fontSize: high * .5, height: 1.35, color: look.text),
                    ),
                    if (score case final score?) _Points(won ? '+$score' : '$score', high: high - 13),
                  ],
                ),
              ),
            ),
          ),
          PlayerAvatar(emoji: emoji, avatar: avatar, color: color, size: face, ring: ring),
        ],
      ),
    );
  }
}

class _Points extends StatelessWidget {
  const _Points(this.text, {required this.high});
  final String text;
  final double high;

  @override
  Widget build(BuildContext context) => StillPaint(
    painter: const _PillPainter(),
    child: ConstrainedBox(
      constraints: BoxConstraints(minWidth: high * 1.35, minHeight: high, maxHeight: high),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: high * .32),
        child: Center(
          widthFactor: 1,
          child: Text(
            text,
            textDirection: TextDirection.ltr,
            style: AppText.big.copyWith(fontSize: high * .76, height: 1.3, color: AppColors.ink),
          ),
        ),
      ),
    ),
  );
}

class _PillPainter extends StillPainter {
  const _PillPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(size.height / 2)),
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [SlabLook.gold.light, SlabLook.gold.face]).createShader(box),
    );
  }

  @override
  Object get traits => _PillPainter;

  @override
  double over(Size size) => 2;
}
