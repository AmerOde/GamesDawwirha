import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/fit.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../widgets/board_bar.dart';
import '../widgets/thing.dart';

/// One اربطها ببعض board: things on one side, what goes with each on the
/// other. Link them all with no more than [mistakes] wrong links.
class ConnectBoard extends HarbouqChallenge {
  ConnectBoard({required this.id, required this.title, required this.pairs, required this.mistakes, required this.explanation});

  factory ConnectBoard.fromJson(Map<String, dynamic> j) {
    final pairs = [for (final p in List<List>.from(j['pairs'] as List)) (a: p[0] as String, b: p[1] as String)];
    must(pairs.length >= 2, '${pairs.length} أزواج بس');
    must({for (final p in pairs) p.a}.length == pairs.length && {for (final p in pairs) p.b}.length == pairs.length, 'في شي إله صاحبين');
    return ConnectBoard(id: j.text('id'), title: j.text('title'), pairs: pairs, mistakes: j['mistakes'] as int? ?? 2, explanation: j.text('explanation'));
  }

  @override
  final String id;

  /// What links them, e.g. «كل أداة وصاحب شغلتها».
  final String title;
  final List<({String a, String b})> pairs;

  /// Wrong links allowed; one more and the board is lost.
  final int mistakes;
  @override
  final String explanation;

  /// Each hint gives away one link, from the end of the list.
  @override
  List<String> get hints => [for (final p in pairs.reversed.take(2)) '«${p.a}» مع «${p.b}»'];

  /// The other side in a fresh order, never left matching straight across.
  List<String> shuffledB([Random? rnd]) {
    final bs = [for (final p in pairs) p.b];
    for (var tries = 0; tries < 20; tries++) {
      bs.shuffle(rnd);
      if (!List.generate(bs.length, (i) => bs[i] == pairs[i].b).any((x) => x)) break;
    }
    return bs;
  }
}

class ConnectSpec extends GameSpec<ConnectBoard> {
  const ConnectSpec();

  @override
  HarbouqGame get game => HarbouqGame.connect;

  @override
  ConnectBoard parse(Map<String, dynamic> json) => ConnectBoard.fromJson(json);

  @override
  Widget build(BuildContext context, ConnectBoard challenge, ChallengeHandle handle) =>
      _ConnectView(key: ValueKey(challenge.id), board: challenge, handle: handle);
}

const _linkColors = [Color(0xFF3FBF6B), Color(0xFF4F8CFF), Color(0xFFB57CFF), AppColors.orange, AppColors.coral, AppColors.turquoise];

/// How high a piece is, and what there is between two rows and the two sides.
const _high = 60.0, _between = 11.0, _gutter = 58.0;

class _ConnectView extends StatefulWidget {
  const _ConnectView({super.key, required this.board, required this.handle});
  final ConnectBoard board;
  final ChallengeHandle handle;

  @override
  State<_ConnectView> createState() => _ConnectViewState();
}

class _ConnectViewState extends State<_ConnectView> with SingleTickerProviderStateMixin {
  late final _bs = widget.board.shuffledB();

  /// Linked pairs: index in [pairs] → link number, for its colour.
  final _linked = <int, int>{};
  int? _pickA;
  String? _pickB;
  int _mistakes = 0;
  bool _done = false;

  /// The two that did not belong together: they shake their heads.
  ({int a, String b})? _missed;
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))
    ..addStatusListener((s) {
      if (s.isCompleted) setState(() => _missed = null);
    });

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  int _pairOfB(String b) => widget.board.pairs.indexWhere((p) => p.b == b);

  void _tapA(int i) {
    if (_locked || _linked.containsKey(i)) return;
    Sfx.instance.tap();
    setState(() => _pickA = i);
    _check();
  }

  void _tapB(String b) {
    if (_locked || _linked.containsKey(_pairOfB(b))) return;
    Sfx.instance.tap();
    setState(() => _pickB = b);
    _check();
  }

  bool get _locked => _done || widget.handle.answered;

  void _check() {
    final a = _pickA, b = _pickB;
    if (a == null || b == null) return;
    if (widget.board.pairs[a].b == b) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _linked[a] = _linked.length;
        _pickA = _pickB = null;
      });
      if (_linked.length == widget.board.pairs.length) {
        _done = true;
        widget.handle.answer(true);
      }
      return;
    }
    _mistakes++;
    Sfx.instance.play(Sound.wrong);
    setState(() {
      _missed = (a: a, b: b);
      _pickA = _pickB = null;
    });
    _shake.forward(from: 0);
    if (_mistakes > widget.board.mistakes) {
      _done = true;
      widget.handle.answer(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.board.pairs, answered = widget.handle.answered;
    final painted = Thing.allPainted([for (final p in pairs) p.a]);
    Color? colorOf(int pair) => switch (_linked[pair]) {
      final n? => _linkColors[n % _linkColors.length],
      null => null,
    };

    Widget chip(String text, int pair, {required bool picked, required bool missed, required VoidCallback onTap}) {
      final color = colorOf(pair);
      final piece = _Chip(
        text: text,
        painted: painted,
        look: missed
            ? SlabLook.wrong
            : color != null
            ? SlabLook.of(color, text: Colors.white)
            : answered
            ? SlabLook.off
            : picked
            ? SlabLook.gold
            : SlabLook.violet,
        picked: picked,
        onTap: color != null || answered ? null : onTap,
      );
      return AnimatedBuilder(
        animation: _shake,
        child: piece,
        builder: (_, child) {
          final t = _shake.value;
          return Transform.translate(offset: Offset(missed ? 7 * sin(6 * pi * t) * (1 - t) : 0, 0), child: child);
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        BoardBar(label: 'الروابط', found: _linked.length, of: pairs.length, left: max(0, widget.board.mistakes - _mistakes)),
        const SizedBox(height: 10),
        Center(
          child: Slab(
            look: SlabLook.gold,
            radius: 17,
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 1),
            child: Text(widget.board.title, style: AppText.big.copyWith(fontSize: 23, height: 1.5, color: AppColors.ink)),
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: -.3, curve: Curves.easeOutBack),
        const SizedBox(height: 14),
        Stack(
          children: [
            Column(
              spacing: _between,
              children: [
                for (var r = 0; r < pairs.length; r++)
                  Row(
                    children: [
                      Expanded(
                        child: chip(pairs[r].a, r, picked: _pickA == r, missed: _missed?.a == r, onTap: () => _tapA(r)),
                      ),
                      const SizedBox(width: _gutter),
                      Expanded(
                        child: chip(_bs[r], _pairOfB(_bs[r]), picked: _pickB == _bs[r], missed: _missed?.b == _bs[r], onTap: () => _tapB(_bs[r])),
                      ),
                    ],
                  ).animate(delay: (80 * r).ms).fadeIn(duration: 200.ms).slideX(begin: .1, curve: Curves.easeOutBack),
              ],
            ),
            // Once it is over all of them show: those the player missed are grey.
            Positioned.fill(
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey((_linked.length, answered)),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOut,
                  builder: (_, t, _) => CustomPaint(
                    painter: _Strings([
                      for (final (i, p) in pairs.indexed)
                        if (colorOf(i) ?? (answered ? const Color(0xFF9184B8) : null) case final color?)
                          (
                            from: i,
                            to: _bs.indexOf(p.b),
                            color: color,
                            drawn: _linked[i] == null || (_linked[i] == _linked.length - 1 && !(answered && !_won)) ? t : 1.0,
                          ),
                    ], rows: pairs.length),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  bool get _won => _linked.length == widget.board.pairs.length;
}

/// The strings between the two sides, tied to a peg at both ends.
class _Strings extends CustomPainter {
  const _Strings(this.strings, {required this.rows});

  /// From which row on the right to which on the left, and how much of it is there.
  final List<({int from, int to, Color color, double drawn})> strings;
  final int rows;

  @override
  void paint(Canvas canvas, Size size) {
    final right = (size.width + _gutter) / 2, left = (size.width - _gutter) / 2;
    double y(int row) => row * (_high + _between) + (_high - 5) / 2;
    for (var r = 0; r < rows; r++) {
      _peg(canvas, Offset(right, y(r)));
      _peg(canvas, Offset(left, y(r)));
    }
    for (final s in strings) {
      final from = Offset(right, y(s.from)), to = Offset(left, y(s.to));
      final whole = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx - 34, from.dy, to.dx + 34, to.dy, to.dx, to.dy);
      final string = s.drawn >= 1 ? whole : _part(whole, s.drawn);
      Paint pen(Color color, double wide) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = wide
        ..color = color;
      canvas
        ..drawPath(string, pen(Slab.ink, 9))
        ..drawPath(string, pen(s.color, 5))
        ..drawPath(string.shift(const Offset(0, -1)), pen(Colors.white.withValues(alpha: .45), 1.4));
      _knot(canvas, from, s.color);
      if (s.drawn >= 1) _knot(canvas, to, s.color);
    }
  }

  static Path _part(Path whole, double part) {
    final line = whole.computeMetrics().first;
    return line.extractPath(0, line.length * part);
  }

  static void _peg(Canvas canvas, Offset at) => canvas
    ..drawCircle(at + const Offset(0, 1.5), 8, Paint()..color = Slab.ink)
    ..drawCircle(at, 6.2, Paint()..color = AppColors.gold)
    ..drawCircle(at, 3, Paint()..color = Slab.ink);

  static void _knot(Canvas canvas, Offset at, Color color) => canvas
    ..drawCircle(at + const Offset(0, 1), 9.5, Paint()..color = Slab.ink)
    ..drawCircle(at, 7.2, Paint()..color = color)
    ..drawCircle(at - const Offset(1.6, 2), 2.4, Paint()..color = Colors.white.withValues(alpha: .6));

  @override
  bool shouldRepaint(_Strings old) => true;
}

/// One of the pieces to link: a word, or the picture of a thing.
class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.painted, required this.look, required this.picked, required this.onTap});
  final String text;
  final bool painted, picked;
  final SlabLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: picked ? 1.05 : 1,
    duration: const Duration(milliseconds: 160),
    curve: Curves.easeOutBack,
    child: SizedBox(
      height: _high,
      child: PressSlab(
        look: look,
        radius: 18,
        depth: 5,
        quiet: true,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Center(
          child: text.runes.every((r) => r > 0x2000)
              ? Thing(text, size: 42, painted: painted)
              : FitText(text, style: AppText.button.copyWith(fontSize: 20, height: 1.15, color: look.text)),
        ),
      ),
    ),
  );
}
