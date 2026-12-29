import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/ink_stamp.dart';
import '../widgets/juice.dart';
import '../widgets/slab.dart';
import '../widgets/still_picture.dart';
import '../widgets/tokens.dart';
import '../widgets/woven_title.dart';
import 'case_file.dart';
import 'case_pieces.dart';

/// The file of a case, as it stands in a drawer: the one after it covers its
/// lower edge, and their tabs are next to each other.
class CaseFolder extends StatelessWidget {
  const CaseFolder({super.key, required this.file, required this.number, required this.open, required this.stars, required this.onTap});
  final CaseFile file;
  final int number;
  final bool open;

  /// Null when it was not finished yet.
  final int? stars;
  final VoidCallback onTap;

  /// How much of it can be seen, and how much is under the next one.
  static const high = 112.0, under = 16.0;

  static const _paper = SlabLook(light: Color(0xFFFFE9B8), face: Color(0xFFF4C875), side: Color(0xFFA9691F), text: AppColors.ink);
  static const _shut = SlabLook(light: Color(0xFF6E59A6), face: Color(0xFF4C3A80), side: Color(0xFF241347), text: Color(0xFFCDBFEA));

  @override
  Widget build(BuildContext context) {
    final look = open ? _paper : _shut, stars = this.stars;
    return SizedBox(
      height: high,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        maxHeight: high + under,
        child: PressScale(
          onTap: onTap,
          scale: .97,
          child: StillPicture(
            key: ValueKey((open, stars)),
            child: LayoutBuilder(
              builder: (context, box) {
                final tab = switch ((number - 1) % 3) {
                  0 => box.maxWidth - _FolderPainter.tab.width - 24,
                  1 => (box.maxWidth - _FolderPainter.tab.width) / 2,
                  _ => 24.0,
                };
                return CustomPaint(
                  painter: _FolderPainter(look: look, at: tab),
                  child: Stack(
                    children: [
                      Positioned(
                        left: tab,
                        top: 2,
                        width: _FolderPainter.tab.width,
                        height: _FolderPainter.tab.height,
                        child: Center(
                          child: Text('قضية $number', style: AppText.big.copyWith(fontSize: 17, height: 1.3, color: look.text)),
                        ),
                      ),
                      Positioned.fill(
                        top: _FolderPainter.front,
                        bottom: under + 2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              // It sticks out of the file.
                              Transform.translate(
                                offset: const Offset(0, -5),
                                child: Transform.rotate(
                                  angle: number.isOdd ? .07 : -.06,
                                  child: CasePhoto(file, size: 66, closed: !open),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(open ? file.title : '؟؟؟', style: AppText.big.copyWith(fontSize: 25, height: 1.25, color: look.text)),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        open ? '${file.suspects.length} مشتبه فيهم • ${file.evidence.length} أدلة' : 'ملف سرّي',
                                        style: AppText.small.copyWith(fontSize: 14.5, height: 1.3, color: open ? WovenTitle.ink : look.text),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (stars != null)
                                TokenRow(Token.star, stars, size: 27, gap: 1)
                              else if (open)
                                Transform.rotate(angle: -.13, child: const InkStamp('جديدة', size: 23)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A folder of thick paper with a tab, and what is in it looking out.
class _FolderPainter extends CustomPainter {
  const _FolderPainter({required this.look, required this.at});
  final SlabLook look;

  /// Where the tab begins.
  final double at;

  static const tab = Size(104, 25), _depth = 4.0, _line = Slab.line, _radius = 15.0;

  /// How far down its front sheet begins.
  static const front = 37.0;

  /// The sheet at the back, [by] smaller on all sides.
  Path _back(Size size, double by) {
    final l = by, r = size.width - by, t = tab.height + by, b = size.height - _depth - by, corner = _radius - by, round = Radius.circular(corner);
    final from = at + by, to = at + tab.width - by, s = 8.0;
    return Path()
      ..moveTo(l, t + corner)
      ..arcToPoint(Offset(l + corner, t), radius: round)
      ..lineTo(from - s, t)
      ..cubicTo(from, t, from - s * .4, by, from + s, by)
      ..lineTo(to - s, by)
      ..cubicTo(to + s * .4, by, to, t, to + s, t)
      ..lineTo(r - corner, t)
      ..arcToPoint(Offset(r, t + corner), radius: round)
      ..lineTo(r, b - corner)
      ..arcToPoint(Offset(r - corner, b), radius: round)
      ..lineTo(l + corner, b)
      ..arcToPoint(Offset(l, b - corner), radius: round)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = Slab.ink, all = _back(size, 0), face = _back(size, _line);
    canvas
      ..drawPath(all.shift(const Offset(0, _depth)), ink)
      ..drawPath(all, ink)
      ..drawPath(face.shift(const Offset(0, _depth)), Paint()..color = look.side)
      ..drawPath(face, Paint()..color = Color.lerp(look.face, look.side, .28)!)
      ..save()
      ..clipPath(face);
    // Sheets that were not put in straight.
    final sheet = Paint()..color = Color.lerp(Colors.white, look.face, .12)!, edge = Paint()..color = Slab.ink.withValues(alpha: .5);
    for (final (turn, top) in const [(.009, 29.0), (-.007, 32.0)]) {
      final paper = Rect.fromLTRB(13, top, size.width - 13, size.height);
      canvas
        ..save()
        ..translate(size.width / 2, top)
        ..rotate(turn)
        ..translate(-size.width / 2, -top)
        ..drawRect(paper.inflate(1.2), edge)
        ..drawRect(paper, sheet)
        ..restore();
    }
    canvas.restore();
    // The sheet in front.
    final box = RRect.fromLTRBR(_line, front, size.width - _line, size.height - _depth - _line, const Radius.circular(_radius - _line));
    canvas
      ..drawRRect(box.inflate(1.8).shift(const Offset(0, -1)), Paint()..color = Slab.ink.withValues(alpha: .75))
      ..drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [look.light, look.face, Color.lerp(look.face, look.side, .3)!],
            stops: const [0, .7, 1],
          ).createShader(box.outerRect),
      )
      ..drawRRect(
        box.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: .4),
      );
  }

  @override
  bool shouldRepaint(_FolderPainter old) => old.look != look || old.at != at;
}
