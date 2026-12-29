import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_card.dart';
import '../../widgets/slab.dart';

/// How a small card lies on the board.
enum CardSide {
  back(null),
  open(null),

  /// Its other one has been found.
  matched(SlabLook.right),

  /// The one next to it is not its other one.
  missed(SlabLook.wrong);

  const CardSide(this.tint);
  final SlabLook? tint;
}

/// A small card of a board. There are many of them and they have a lot on
/// them: each kind is drawn once, and all of that kind show that picture.
class SmallCardPainter extends CustomPainter {
  const SmallCardPainter(this.color, this.side);
  final Color color;
  final CardSide side;

  static const _side = 176.0, _sharp = 1.75, _shadow = 6.0;
  static final _made = <(Color, CardSide), ui.Image>{};

  static ui.Image _make(Color color, CardSide side) {
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(_sharp);
    ShowCardPainter(color: side.tint?.face ?? color, back: side == CardSide.back).paint(canvas, const Size.square(_side));
    if (side.tint case final tint?) {
      const gold = ShowCard.gold;
      canvas.drawRRect(
        RRect.fromLTRBR(gold, gold, _side - gold, _side - ShowCard.depth - gold - ShowCard.hem, const Radius.circular(ShowCard.radius - gold)),
        Paint()..color = tint.light.withValues(alpha: .38),
      );
    }
    if (side == CardSide.back) _sign(canvas, color);
    final picture = recorder.endRecording(), image = picture.toImageSync((_side * _sharp).round(), ((_side + _shadow) * _sharp).round());
    picture.dispose();
    return image;
  }

  static void _sign(Canvas canvas, Color color) {
    const coin = 92.0;
    canvas
      ..save()
      ..translate((_side - coin) / 2, (_side - ShowCard.depth - coin) / 2);
    const MedalPainter(look: SlabLook.gold, core: SlabLook.paper).paint(canvas, const Size.square(coin));
    final sign = TextPainter(
      text: TextSpan(
        text: '؟',
        style: TextStyle(fontFamily: AppFonts.display, fontSize: coin * .66, height: 1.36, color: SlabLook.deep(color, .8)),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    sign.paint(canvas, Offset((coin - sign.width) / 2, (coin - sign.height) / 2));
    canvas.restore();
    sign.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final image = _made[(color, side)] ??= _make(color, side);
    // Its shadow is under its box.
    final box = Offset.zero & Size(size.width, size.height * (_side + _shadow) / _side);
    canvas.drawImageRect(image, Offset.zero & Size(image.width.toDouble(), image.height.toDouble()), box, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(SmallCardPainter old) => old.color != color || old.side != side;
}
