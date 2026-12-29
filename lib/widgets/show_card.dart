import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'medal.dart';
import 'sadu.dart';
import 'show_title.dart';
import 'slab.dart';

/// How high a [ShowCard] is.
enum CardFit {
  /// All the height there is.
  fill,

  /// As high as what is on it.
  hug,

  /// The same, but never higher than the room there is: then what is on it has
  /// to get smaller.
  shrink,
}

/// The card of a show, in a golden frame: a band in the [color] of what it is
/// about, with [band] on it, and under that the paper with the [child].
class ShowCard extends StatelessWidget {
  const ShowCard({
    super.key,
    this.color = const Color(0xFF6A3FC4),
    this.band,
    this.high = 52,
    this.padding = const EdgeInsets.fromLTRB(14, 8, 14, 6),
    this.fit = CardFit.fill,
    this.child,
  });
  final Color color;

  final CardFit fit;

  /// Null for a card that is all paper.
  final Widget? band;

  /// How high the band is.
  final double high;
  final EdgeInsetsGeometry padding;
  final Widget? child;

  /// How wide the gold is, how far its side sticks out below, and the woven
  /// edge at the end of the paper.
  static const gold = 9.0, depth = 7.0, hem = 11.0, radius = 28.0;

  @override
  Widget build(BuildContext context) {
    final paper = SizedBox(
      width: double.infinity,
      child: Padding(padding: padding, child: child),
    );
    return CustomPaint(
      painter: ShowCardPainter(color: color, high: band == null ? 0 : high),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(gold, gold, gold, gold + depth),
        child: Column(
          mainAxisSize: fit == CardFit.fill ? MainAxisSize.max : MainAxisSize.min,
          children: [
            if (band != null) SizedBox(height: high, width: double.infinity, child: band),
            switch (fit) {
              CardFit.fill => Expanded(child: paper),
              CardFit.hug => paper,
              CardFit.shrink => Flexible(child: paper),
            },
            const SizedBox(height: hem),
          ],
        ),
      ),
    );
  }
}

/// A [ShowCard] with a name on its band and a picture that is too big for it:
/// it leans out over the frame.
class TopicCard extends StatelessWidget {
  const TopicCard({
    super.key,
    required this.color,
    required this.label,
    this.art,
    this.picture,
    this.artHigh = 70,
    this.high = 52,
    this.clock = 0,
    this.padding = const EdgeInsets.fromLTRB(14, 8, 14, 6),
    this.fit = CardFit.fill,
    required this.child,
  });
  final Color color;
  final String label;
  final String? art;

  /// In place of [art].
  final Widget? picture;
  final double artHigh;

  /// How high the band is.
  final double high;

  /// How much of the middle of the band something else takes, such as a clock.
  final double clock;
  final EdgeInsetsGeometry padding;
  final CardFit fit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final name = Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
      child: Center(child: ShowTitle.cream(label, size: 25)),
    );
    final picture = this.picture ?? (art == null ? null : Image.asset(art!, height: artHigh, filterQuality: FilterQuality.medium));
    final room = picture == null ? 0.0 : artHigh;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ShowCard(
          color: color,
          high: high,
          padding: padding,
          fit: fit,
          band: Row(
            children: clock > 0
                ? [Expanded(child: name), SizedBox(width: clock), const Spacer()]
                : [SizedBox(width: room), Expanded(child: name), SizedBox(width: room + 14)],
          ),
          child: child,
        ),
        if (picture != null)
          PositionedDirectional(
            top: high + 2 - artHigh * .92,
            end: 18,
            child: Transform.rotate(angle: -.12, child: picture),
          ),
      ],
    );
  }
}

/// The other side of a [ShowCard]: nothing of what is on it shows.
class ShowCardBack extends StatelessWidget {
  const ShowCardBack({super.key, this.color = AppColors.cardBack2, this.medal});
  final Color color;

  /// What is in the middle of it, when it is not a question mark.
  final Widget? medal;

  /// How big that is.
  static const size = 112.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: ShowCardPainter(color: color, back: true),
    child: Padding(
      padding: const EdgeInsets.only(bottom: ShowCard.depth),
      child: Align(
        // A little above the middle: what to do with the card is said below it.
        alignment: const Alignment(0, -.24),
        child:
            medal ??
            const Medal(
              size: size,
              core: SlabLook.paper,
              child: Text(
                '؟',
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontFamily: AppFonts.display, fontSize: size * .66, height: 1.36, color: AppColors.cardBack2),
              ),
            ),
      ),
    ),
  );
}

/// Paints a [ShowCard], or its back.
class ShowCardPainter extends CustomPainter {
  const ShowCardPainter({required this.color, this.high = 0, this.back = false});
  final Color color;
  final double high;
  final bool back;

  static const _groove = Color(0xFF3A1206), _line = Slab.line;

  @override
  void paint(Canvas canvas, Size size) {
    const depth = ShowCard.depth, gold = ShowCard.gold, r = ShowCard.radius;
    final all = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(r));
    final face = RRect.fromLTRBR(_line, _line, size.width - _line, size.height - depth - _line, const Radius.circular(r - _line));
    final inside = RRect.fromLTRBR(gold, gold, size.width - gold, size.height - depth - gold, const Radius.circular(r - gold));
    final light = Color.lerp(color, Colors.white, .22)!, deep = SlabLook.deep(color, .62);
    canvas
      ..drawRRect(all.shift(const Offset(0, 9)).deflate(5), Paint()..color = const Color(0x30000000))
      ..drawRRect(all.shift(const Offset(0, 5)), Paint()..color = const Color(0x47000000))
      ..drawRRect(all, Paint()..color = Slab.ink)
      ..drawRRect(
        RRect.fromLTRBR(_line, _line + depth, size.width - _line, size.height - _line, const Radius.circular(r - _line)),
        Paint()..color = const Color(0xFF9A5208),
      )
      ..drawRRect(
        face,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF0B8), AppColors.gold, Color(0xFFE48D14), Color(0xFFFFD65C), Color(0xFFE48D14)],
            stops: [0, .22, .52, .78, 1],
          ).createShader(face.outerRect),
      )
      ..drawRRect(
        face.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: .6),
      )
      ..drawRRect(inside.inflate(1.6), Paint()..color = _groove)
      ..save()
      ..clipRRect(inside);
    back ? _paintBack(canvas, inside.outerRect, light, deep) : _paintFront(canvas, inside.outerRect, light, deep);
    canvas.restore();
  }

  void _paintBack(Canvas canvas, Rect box, Color light, Color deep) {
    final strips = [Rect.fromLTWH(box.left, box.top + 9, box.width, 15), Rect.fromLTWH(box.left, box.bottom - 24, box.width, 15)];
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          radius: .95,
          colors: [Color.lerp(color, const Color(0xFFFFC04A), .62)!, color, deep],
          stops: const [0, .55, 1],
        ).createShader(box),
    );
    Sadu.field(canvas, box, Colors.white.withValues(alpha: .1));
    for (final strip in strips) {
      canvas.drawRect(strip.inflate(3), Paint()..color = deep.withValues(alpha: .75));
      Sadu.strip(canvas, strip, const Color(0xFFFFDF90));
    }
  }

  void _paintFront(Canvas canvas, Rect box, Color light, Color deep) {
    final paper = Rect.fromLTRB(box.left, box.top + high, box.right, box.bottom);
    canvas.drawRect(
      paper,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFDF6), Color(0xFFFFF6E2), Color(0xFFF9E4BC)],
          stops: [0, .6, 1],
        ).createShader(paper),
    );
    final hem = Rect.fromLTWH(box.left, box.bottom - ShowCard.hem, box.width, ShowCard.hem);
    canvas.drawRect(hem, Paint()..color = high > 0 ? Color.lerp(color, deep, .4)! : color);
    Sadu.strip(canvas, hem.deflate(1.5), const Color(0xFFFFE7B0));
    if (high == 0) return;

    final band = Rect.fromLTWH(box.left, box.top, box.width, high), under = Rect.fromLTWH(box.left, band.bottom, box.width, 12);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, Color.lerp(color, deep, .55)!],
          stops: const [0, .5, 1],
        ).createShader(band),
    );
    canvas
      ..save()
      ..clipRect(band);
    Sadu.field(canvas, band, Colors.white.withValues(alpha: .1), step: 26);
    canvas
      ..restore()
      // Its golden edge lies on the paper and throws a shadow.
      ..drawRect(
        under,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x5C5A2A00), Color(0x005A2A00)],
          ).createShader(under),
      )
      ..drawRect(Rect.fromLTWH(box.left, band.bottom - 2, box.width, 5.5), Paint()..color = _groove)
      ..drawRect(Rect.fromLTWH(box.left, band.bottom - 1, box.width, 3), Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(ShowCardPainter old) => old.color != color || old.high != high || old.back != back;
}
