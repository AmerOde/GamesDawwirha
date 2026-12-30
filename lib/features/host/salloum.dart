import 'dart:async';
import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/still_paint.dart';

/// The host's moods, as listed in GAME_DESIGN.md §5, plus the extra
/// expressions from the character sheet.
enum HostMood {
  normal('normal'),
  happy('laugh'),
  shocked('shocked'),
  thinking('doubt'),
  celebrating('win'),
  sad('lose'),
  puzzled('puzzled'),
  angry('angry'),
  sarcastic('sarcastic'),
  pointing('point'),
  announcing('megaphone'),
  cheeky('cheeky'),
  laughing('tears'),
  facepalm('facepalm'),
  cool('cool'),
  wink('wink'),
  thumbsUp('thumbsup');

  const HostMood(this.art);

  /// File name part of `assets/images/salloum/salloum_<art>.webp`.
  final String art;

  String get asset => 'assets/images/salloum/salloum_$art.webp';

  /// The closest of the six moods the drawn fallback knows.
  HostMood get drawn => switch (this) {
    puzzled || cheeky => thinking,
    angry => shocked,
    sarcastic || pointing => normal,
    announcing || laughing || wink || thumbsUp => happy,
    facepalm => sad,
    cool => normal,
    _ => this,
  };
}

/// سلّوم, the game's host.
///
/// Shown from the character-sheet PNGs in `assets/images/salloum/`. The face
/// drawn in code stays as the fallback if an image is missing, and a Rive rig
/// can later replace both behind this same widget.
class Salloum extends StatefulWidget {
  const Salloum({super.key, this.mood = HostMood.normal, this.size = 160});

  final HostMood mood;
  final double size;

  @override
  State<Salloum> createState() => _SalloumState();
}

class _SalloumState extends State<Salloum> with SingleTickerProviderStateMixin {
  late final _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 160));
  Timer? _timer;
  final _rnd = Random();

  @override
  void initState() {
    super.initState();
    _scheduleBlink();
  }

  void _scheduleBlink() {
    _timer = Timer(Duration(milliseconds: 2200 + _rnd.nextInt(2600)), () async {
      if (!mounted) return;
      await _blink.forward();
      if (!mounted) return;
      await _blink.reverse();
      _scheduleBlink();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drawn = AnimatedBuilder(
      animation: _blink,
      builder: (_, _) => CustomPaint(size: Size.square(widget.size), painter: _SalloumPainter(widget.mood.drawn, _blink.value)),
    );
    final face = AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.elasticOut)),
        child: FadeTransition(opacity: a, child: child),
      ),
      child: SoftImage(
        artFor(context, widget.mood.asset, high: widget.size),
        key: ValueKey(widget.mood),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        instead: drawn,
      ),
    );

    // Idle "breathing" bob; livelier when he is celebrating.
    const livelyMoods = {HostMood.celebrating, HostMood.happy, HostMood.announcing, HostMood.angry};
    final lively = livelyMoods.contains(widget.mood);
    return SizedBox.square(
      dimension: widget.size,
      child: face.restless(
        key: ValueKey(lively),
        (a) => a.moveY(begin: 0, end: lively ? -8 : -3, duration: lively ? 380.ms : 1400.ms, curve: Curves.easeInOut),
      ),
    );
  }
}

class _SalloumPainter extends CustomPainter {
  _SalloumPainter(this.mood, this.blink);

  final HostMood mood;
  final double blink;

  static const ink = Color(0xFF231A2E);
  static const skin = Color(0xFFEDB98A);
  static const skinShade = Color(0xFFD99A6C);
  static const cloth = Color(0xFFFBF8F1);
  static const clothShade = Color(0xFFE3DCCD);
  static const agal = Color(0xFF1C1824);

  Paint get _outline => Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _fillStroke(Canvas c, Path p, Color fill) {
    c.drawPath(p, Paint()..color = fill);
    c.drawPath(p, _outline);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Draw in a 100x100 space.
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    // Soft shadow under him.
    canvas.drawOval(const Rect.fromLTWH(18, 94, 64, 8), Paint()..color = Colors.black.withValues(alpha: .25));

    // Thobe (shoulders).
    final thobe = Path()
      ..moveTo(12, 100)
      ..cubicTo(12, 84, 26, 77, 50, 77)
      ..cubicTo(74, 77, 88, 84, 88, 100)
      ..close();
    _fillStroke(canvas, thobe, cloth);
    canvas.drawLine(const Offset(50, 82), const Offset(50, 97), _outline..strokeWidth = 1.2);
    canvas.drawCircle(const Offset(50, 86), 1.3, Paint()..color = ink);

    // Ghutra side drapes, behind the face.
    final drapeR = Path()
      ..moveTo(26, 40)
      ..cubicTo(20, 58, 16, 74, 18, 90)
      ..lineTo(34, 86)
      ..cubicTo(32, 74, 32, 60, 33, 50)
      ..close();
    final drapeL = Path()
      ..moveTo(74, 40)
      ..cubicTo(80, 58, 84, 74, 82, 90)
      ..lineTo(66, 86)
      ..cubicTo(68, 74, 68, 60, 67, 50)
      ..close();
    _fillStroke(canvas, drapeR, cloth);
    _fillStroke(canvas, drapeL, cloth);
    final fold = Paint()
      ..color = clothShade
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(25, 60), const Offset(22, 84), fold);
    canvas.drawLine(const Offset(75, 60), const Offset(78, 84), fold);

    // Head cloth dome.
    final dome = Path()..addOval(const Rect.fromLTWH(21, 13, 58, 40));
    _fillStroke(canvas, dome, cloth);

    // Face: round and a bit chubby.
    final face = Path()..addOval(const Rect.fromLTWH(28, 31, 44, 44));
    _fillStroke(canvas, face, skin);
    // Ears peeking? No: the ghutra covers them. Chin shade instead.
    canvas.drawArc(
      const Rect.fromLTWH(34, 56, 32, 18),
      .3,
      pi - .6,
      false,
      Paint()
        ..color = skinShade.withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Front edge of the ghutra framing the forehead.
    final band = Path()
      ..moveTo(25, 54)
      ..cubicTo(21, 22, 79, 22, 75, 54)
      ..lineTo(70, 52)
      ..cubicTo(69, 35, 31, 35, 30, 52)
      ..close();
    _fillStroke(canvas, band, cloth);

    // Agal: two dark cords around the head.
    final agalPaint = Paint()
      ..color = agal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(25, 29)
        ..quadraticBezierTo(50, 17, 75, 29),
      agalPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(24, 34)
        ..quadraticBezierTo(50, 22, 76, 34),
      agalPaint,
    );

    // Cheeks.
    final blush = Paint()..color = AppColors.coral.withValues(alpha: mood == HostMood.sad ? .15 : .32);
    canvas.drawCircle(const Offset(36.5, 62), 4.6, blush);
    canvas.drawCircle(const Offset(63.5, 62), 4.6, blush);

    _brows(canvas);
    _eyes(canvas);

    // Nose.
    canvas.drawPath(
      Path()
        ..moveTo(50, 56)
        ..quadraticBezierTo(53.5, 60, 50, 61.5),
      _outline..strokeWidth = 1.5,
    );

    // Mustache.
    final stache = Path()
      ..moveTo(42, 65.5)
      ..quadraticBezierTo(46, 61.5, 50, 63.5)
      ..quadraticBezierTo(54, 61.5, 58, 65.5)
      ..quadraticBezierTo(54, 64.8, 50, 65.8)
      ..quadraticBezierTo(46, 64.8, 42, 65.5)
      ..close();
    canvas.drawPath(stache, Paint()..color = ink);

    _mouth(canvas);

    if (mood == HostMood.celebrating) _sparkles(canvas);
    if (mood == HostMood.sad) _sweat(canvas);
    if (mood == HostMood.thinking) _thinkDots(canvas);
    canvas.restore();
  }

  void _brows(Canvas c) {
    final p = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case HostMood.shocked:
        c.drawPath(
          Path()
            ..moveTo(36, 43)
            ..quadraticBezierTo(41, 39, 46, 42),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(54, 42)
            ..quadraticBezierTo(59, 39, 64, 43),
          p,
        );
      case HostMood.sad:
        c.drawPath(
          Path()
            ..moveTo(36, 47.5)
            ..quadraticBezierTo(41, 46, 46, 44.5),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(54, 44.5)
            ..quadraticBezierTo(59, 46, 64, 47.5),
          p,
        );
      case HostMood.thinking:
        c.drawPath(
          Path()
            ..moveTo(36, 46.5)
            ..quadraticBezierTo(41, 46, 46, 47),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(54, 44)
            ..quadraticBezierTo(59, 40, 64, 43),
          p,
        );
      default:
        c.drawPath(
          Path()
            ..moveTo(36, 46)
            ..quadraticBezierTo(41, 43, 46, 45),
          p,
        );
        c.drawPath(
          Path()
            ..moveTo(54, 45)
            ..quadraticBezierTo(59, 43, 64, 46),
          p,
        );
    }
  }

  void _eyes(Canvas c) {
    const l = Offset(41, 52.5);
    const r = Offset(59, 52.5);
    final dark = Paint()..color = ink;
    final white = Paint()..color = Colors.white;
    final arc = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    switch (mood) {
      case HostMood.happy:
      case HostMood.celebrating:
        // Smiling closed eyes: ^ ^
        for (final e in [l, r]) {
          c.drawPath(
            Path()
              ..moveTo(e.dx - 4, e.dy + 1.5)
              ..quadraticBezierTo(e.dx, e.dy - 4, e.dx + 4, e.dy + 1.5),
            arc,
          );
        }
      case HostMood.shocked:
        for (final e in [l, r]) {
          final h = 5.4 * (1 - blink * .9);
          c.drawOval(Rect.fromCenter(center: e, width: 10, height: h * 2), white);
          c.drawOval(Rect.fromCenter(center: e, width: 10, height: h * 2), _outline);
          c.drawCircle(e, 1.8 * (1 - blink), dark);
        }
      case HostMood.sad:
        for (final e in [l, r]) {
          c.drawOval(Rect.fromCenter(center: e + const Offset(0, 1), width: 5, height: 5.5 * (1 - blink * .9)), dark);
        }
      case HostMood.thinking:
        for (final e in [l, r]) {
          c.drawOval(Rect.fromCenter(center: e, width: 8, height: 9 * (1 - blink * .9)), white);
          c.drawOval(Rect.fromCenter(center: e, width: 8, height: 9 * (1 - blink * .9)), _outline..strokeWidth = 1.4);
          c.drawCircle(e + const Offset(-1.6, -1.8), 2.3 * (1 - blink), dark);
        }
      case HostMood.normal ||
          HostMood.puzzled ||
          HostMood.angry ||
          HostMood.sarcastic ||
          HostMood.pointing ||
          HostMood.announcing ||
          HostMood.cheeky ||
          HostMood.laughing ||
          HostMood.facepalm ||
          HostMood.cool ||
          HostMood.wink ||
          HostMood.thumbsUp:
        for (final e in [l, r]) {
          c.drawOval(Rect.fromCenter(center: e, width: 5.6, height: 7.4 * (1 - blink * .9)), dark);
          if (blink < .5) c.drawCircle(e + const Offset(1, -1.6), 1.2, white);
        }
    }
  }

  void _mouth(Canvas c) {
    final mouthFill = Paint()..color = const Color(0xFF7A1F2B);
    final tongue = Paint()..color = const Color(0xFFFF7E8A);
    switch (mood) {
      case HostMood.normal ||
          HostMood.puzzled ||
          HostMood.angry ||
          HostMood.sarcastic ||
          HostMood.pointing ||
          HostMood.announcing ||
          HostMood.cheeky ||
          HostMood.laughing ||
          HostMood.facepalm ||
          HostMood.cool ||
          HostMood.wink ||
          HostMood.thumbsUp:
        c.drawPath(
          Path()
            ..moveTo(43, 68.5)
            ..quadraticBezierTo(50, 73.5, 57, 68.5),
          _outline..strokeWidth = 2,
        );
      case HostMood.happy:
      case HostMood.celebrating:
        final w = mood == HostMood.celebrating ? 10.5 : 8.5;
        final m = Path()
          ..moveTo(50 - w, 67.5)
          ..lineTo(50 + w, 67.5)
          ..quadraticBezierTo(50 + w * .9, 78, 50, 78.5)
          ..quadraticBezierTo(50 - w * .9, 78, 50 - w, 67.5)
          ..close();
        c.drawPath(m, mouthFill);
        c.save();
        c.clipPath(m);
        c.drawOval(Rect.fromCenter(center: const Offset(50, 78), width: w * 1.2, height: 7), tongue);
        c.drawRect(Rect.fromLTWH(50 - w, 67.5, w * 2, 2.6), Paint()..color = Colors.white);
        c.restore();
        c.drawPath(m, _outline..strokeWidth = 1.8);
      case HostMood.shocked:
        final o = Rect.fromCenter(center: const Offset(50, 71.5), width: 7.5, height: 9.5);
        c.drawOval(o, mouthFill);
        c.drawOval(o, _outline..strokeWidth = 1.8);
      case HostMood.thinking:
        c.drawPath(
          Path()
            ..moveTo(45, 70)
            ..quadraticBezierTo(51, 68.5, 56, 70.5),
          _outline..strokeWidth = 2,
        );
      case HostMood.sad:
        c.drawPath(
          Path()
            ..moveTo(43.5, 72)
            ..quadraticBezierTo(50, 66.5, 56.5, 72),
          _outline..strokeWidth = 2,
        );
    }
  }

  void _sparkles(Canvas c) {
    final p = Paint()..color = AppColors.gold;
    for (final (o, s) in [(const Offset(12, 22), 5.0), (const Offset(88, 18), 6.0), (const Offset(91, 52), 4.0), (const Offset(8, 56), 3.5)]) {
      final star = Path();
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        final rr = i.isEven ? s : s * .35;
        final pt = o + Offset(cos(a) * rr, sin(a) * rr);
        i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(star..close(), p);
    }
  }

  void _sweat(Canvas c) {
    final drop = Path()
      ..moveTo(70, 40)
      ..quadraticBezierTo(74, 46, 72, 48.5)
      ..quadraticBezierTo(68, 49, 68.2, 45.5)
      ..close();
    c.drawPath(drop, Paint()..color = const Color(0xFF8FD9FF));
    c.drawPath(drop, _outline..strokeWidth = 1);
  }

  void _thinkDots(Canvas c) {
    final p = Paint()..color = AppColors.sand;
    c.drawCircle(const Offset(80, 22), 2, p);
    c.drawCircle(const Offset(86, 14), 3, p);
    c.drawCircle(const Offset(94, 5), 4, p);
  }

  @override
  bool shouldRepaint(_SalloumPainter old) => old.mood != mood || old.blink != blink;
}

/// What he says at the moment: when it changes, the old bubble goes back into
/// his mouth, and the new one pops out of it.
class Talk extends StatefulWidget {
  const Talk(this.line, {super.key, this.tailOnRight = true, this.maxWidth = 400, this.delay = Duration.zero});
  final String line;
  final bool tailOnRight;
  final double maxWidth;

  /// How long until he starts with the first line: see [SpeechBubble.delay].
  final Duration delay;

  @override
  State<Talk> createState() => _TalkState();
}

class _TalkState extends State<Talk> {
  late final _first = widget.line;

  @override
  Widget build(BuildContext context) {
    final Talk(:line, :tailOnRight, :maxWidth, :delay) = widget;
    final mouth = tailOnRight ? Alignment.bottomRight : Alignment.bottomLeft;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 380),
      switchOutCurve: const Interval(.65, 1, curve: Curves.easeIn),
      switchInCurve: const Interval(.3, 1, curve: Curves.easeOutBack),
      layoutBuilder: (now, before) => Stack(alignment: mouth, children: [...before, ?now]),
      transitionBuilder: (child, a) => ScaleTransition(scale: a, alignment: mouth, child: child),
      child: SpeechBubble(key: ValueKey(line), text: line, tailOnRight: tailOnRight, maxWidth: maxWidth, delay: line == _first ? delay : Duration.zero),
    );
  }
}

/// A speech bubble for سلّوم's lines. The tail points at him.
///
/// The words come out one after another, as if he is saying them, and the
/// bubble gives a little pop each time the line changes. The full line is laid
/// out from the start (the words still to come are clear), so the bubble never
/// grows while he talks.
class SpeechBubble extends StatefulWidget {
  const SpeechBubble({super.key, required this.text, this.tailOnRight = true, this.fromAbove = false, this.maxWidth = 260, this.delay = Duration.zero});

  final String text;

  /// Wait this long before the first line starts, when the bubble itself
  /// arrives late.
  final Duration delay;
  final bool tailOnRight;

  /// He is above it: the tail points up, from the middle.
  final bool fromAbove;
  final double maxWidth;

  @override
  State<SpeechBubble> createState() => _SpeechBubbleState();
}

class _SpeechBubbleState extends State<SpeechBubble> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  Timer? _later;

  @override
  void initState() {
    super.initState();
    widget.delay == Duration.zero ? _talk() : _later = Timer(widget.delay, _talk);
  }

  @override
  void didUpdateWidget(SpeechBubble old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _talk();
  }

  void _talk() {
    _later?.cancel();
    final ms = (widget.text.length * 24).clamp(260, 1500);
    _c
      ..duration = Duration(milliseconds: ms)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _later?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final far = MediaQuery.disableAnimationsOf(context) ? kAlwaysCompleteAnimation : _c;
    return RepaintBoundary(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maxWidth),
        child: AnimatedBuilder(
          animation: far,
          builder: (_, child) => Transform.scale(
            // A quick squash-and-pop at the start of each line.
            scale: far.value < .25 ? 1 + .06 * sin(far.value / .25 * pi) : 1,
            alignment: widget.fromAbove ? Alignment.topCenter : (widget.tailOnRight ? Alignment.bottomRight : Alignment.bottomLeft),
            child: child,
          ),
          child: StillPaint(
            painter: _BubblePainter(widget.tailOnRight, widget.fromAbove),
            child: Padding(
              padding: widget.fromAbove ? const EdgeInsets.fromLTRB(18, 24, 18, 14) : const EdgeInsets.fromLTRB(18, 14, 18, 24),
              child: ShrinkToFit(
                child: Said(
                  widget.text,
                  far: far,
                  child: Text(
                    widget.text,
                    style: AppText.body.copyWith(color: AppColors.ink, fontSize: 19),
                    textAlign: TextAlign.center,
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

/// Lets the words of [text] be heard one by one, whatever is behind them. They
/// are set as a whole, and as long as he talks each line by itself too: what he
/// hasn't said of it yet is not there.
class Said extends SingleChildRenderObjectWidget {
  const Said(this.text, {super.key, required this.far, required Text super.child});
  final String text;

  /// How far he is with it, 0 to 1.
  final Animation<double> far;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSaid(text, far);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderSaid)
    ..text = text
    ..far = far;
}

class _RenderSaid extends RenderProxyBox {
  _RenderSaid(this._text, this._far);

  String _text;
  set text(String text) {
    if (text == _text) return;
    _text = text;
    _forget();
    markNeedsPaint();
  }

  Animation<double> _far;
  set far(Animation<double> far) {
    if (far == _far) return;
    if (attached) {
      _far.removeListener(markNeedsPaint);
      far.addListener(markNeedsPaint);
    }
    _far = far;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _far.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _far.removeListener(markNeedsPaint);
    _forget();
    super.detach();
  }

  List<_Line>? _lines;

  void _forget() {
    for (final line in _lines ?? const <_Line>[]) {
      line.words.dispose();
    }
    _lines = null;
  }

  @override
  void performLayout() {
    super.performLayout();
    _forget();
  }

  /// The words of a line, and where they begin, by the first letter.
  List<_Line> _find() {
    final all = child! as RenderParagraph, starts = <(int, Offset)>[];
    for (final word in _Line.word.allMatches(_text)) {
      final at = _Line.place(all.getBoxesForSelection, word);
      if (at != null && (starts.isEmpty || at.dy > starts.last.$2.dy + 1)) starts.add((word.start, at));
    }
    return [
      for (final (i, (start, at)) in starts.indexed) _Line(all, _text.substring(start, i + 1 < starts.length ? starts[i + 1].$1 : null).trimRight(), start, at),
    ];
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_far.value >= 1) {
      _forget();
      return super.paint(context, offset);
    }
    final heard = _far.value * _text.length;
    // From below: signs over the letters of a line reach up into the line above
    // it, which is on top of the covers then.
    for (final line in (_lines ??= _find()).reversed) {
      if (heard > line.start) line.paint(context.canvas, offset, heard);
    }
  }
}

/// One line of what he says, set by itself: so nothing is seen of the lines
/// below it before their time.
class _Line {
  /// The [text] from the letter [start] on, the first word of which is [at].
  factory _Line(RenderParagraph all, String text, int start, Offset at) {
    final words = TextPainter(
      text: TextSpan(text: text, style: all.text.style),
      textAlign: all.textAlign,
      textDirection: all.textDirection,
      textScaler: all.textScaler,
      locale: all.locale,
      strutStyle: all.strutStyle,
      textHeightBehavior: all.textHeightBehavior,
    )..layout();
    return _Line._(start, words, at - (place(words.getBoxesForSelection, word.firstMatch(text)!) ?? Offset.zero), [
      for (final word in word.allMatches(text))
        (
          at: [
            for (final box in words.getBoxesForSelection(
              TextSelection(baseOffset: word.start, extentOffset: word.end),
              boxHeightStyle: BoxHeightStyle.max,
            ))
              // Dots reach out below, other signs above, and the tail of a last
              // letter into the space after it.
              Rect.fromLTRB(
                box.left - (box.bottom - box.top) * .1,
                box.top - (box.bottom - box.top) * .3,
                box.right + (box.bottom - box.top) * .1,
                box.bottom + (box.bottom - box.top) * .3,
              ),
          ].reduce((a, b) => a.expandToInclude(b)),
          before: start + word.start,
          letters: word.end - word.start,
        ),
    ]);
  }

  _Line._(this.start, this.words, this._at, this._places);

  static final word = RegExp(r'\S+');

  /// The upper right corner of a word.
  static Offset? place(List<TextBox> Function(TextSelection, {BoxHeightStyle boxHeightStyle}) boxes, Match word) {
    final at = boxes(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
      boxHeightStyle: BoxHeightStyle.max,
    );
    if (at.isEmpty) return null;
    // More than one: a number or a sign in it, or it goes on in the next line.
    final top = at.map((box) => box.top).reduce(min);
    return Offset(
      [
        for (final box in at)
          if (box.top < top + 1) box.right,
      ].reduce(max),
      top,
    );
  }

  /// The letters before it.
  final int start;
  final TextPainter words;
  final Offset _at;

  /// The place of each word, the letters before it, and its own.
  final List<({Rect at, int before, int letters})> _places;

  /// As much of it as was [heard]: every word up to the one he is at, and that
  /// one as if it was being written.
  void paint(Canvas canvas, Offset offset, double heard) {
    final (at: _, :before, :letters) = _places.last;
    if (heard >= before + letters) return words.paint(canvas, offset + _at);
    Rect? there;
    for (final (:at, :before, :letters) in _places) {
      final far = ((heard - before) / letters).clamp(0.0, 1.0);
      if (far == 0) break;
      final word = Rect.fromLTRB(at.right - at.width * far, at.top, at.right, at.bottom);
      there = there?.expandToInclude(word) ?? word;
    }
    if (there == null) return;
    canvas
      ..save()
      ..clipRect(there.shift(offset + _at));
    words.paint(canvas, offset + _at);
    canvas.restore();
  }
}

class _BubblePainter extends StillPainter {
  const _BubblePainter(this.tailOnRight, this.fromAbove);
  final bool tailOnRight;
  final bool fromAbove;
  static const face = AppColors.cream;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, fromAbove ? 10 : 0, size.width, size.height - 10), const Radius.circular(22));
    final tx = tailOnRight ? size.width - 36 : 36.0, middle = size.width / 2;
    final tail = Path()
      ..addPolygon(
        fromAbove
            ? [Offset(middle - 11, 12), Offset(middle, 0), Offset(middle + 11, 12)]
            : [Offset(tx - 10, size.height - 12), Offset(tx + (tailOnRight ? 11 : -11), size.height), Offset(tx + 10, size.height - 12)],
        true,
      );
    // One shape, with an ink line around it like everything painted here.
    final path = Path.combine(PathOperation.union, Path()..addRRect(body), tail);
    canvas
      ..drawPath(path.shift(const Offset(0, 5)), Paint()..color = Colors.black.withValues(alpha: .28))
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 5
          ..color = const Color(0xFF2A0F3A),
      )
      ..drawPath(path, Paint()..color = face);
  }

  @override
  Object get traits => (tailOnRight, fromAbove);
}
