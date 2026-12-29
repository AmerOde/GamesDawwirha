import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../widgets/board_bar.dart';
import '../widgets/small_card.dart';
import '../widgets/thing.dart';

/// One ذاكرتك حديد؟ board: pairs of pictures face down. Match them all before
/// the time runs out, with no more than [misses] wrong flips.
class MemoryBoard extends HarbouqChallenge {
  MemoryBoard({required this.id, required this.pictures, required this.misses, required this.explanation});

  factory MemoryBoard.fromJson(Map<String, dynamic> j) {
    final pictures = j.texts('pictures');
    must(pictures.length >= 2, '${pictures.length} صور بس');
    return MemoryBoard(
      id: j.text('id'),
      pictures: pictures,
      misses: j['misses'] as int? ?? pictures.length + 2,
      explanation: j['explanation'] as String? ?? 'ذاكرتك حديد فعلاً!',
    );
  }

  @override
  final String id;

  /// One of each picture; the board holds two of each.
  final List<String> pictures;

  /// Wrong flips allowed; one more and the board is lost.
  final int misses;
  @override
  final String explanation;

  /// Memory has no word hints: the board is the whole puzzle.
  @override
  List<String> get hints => const [];

  /// The cards, two of each picture, in a fresh order.
  List<String> deal([Random? rnd]) => [...pictures, ...pictures]..shuffle(rnd);
}

class MemorySpec extends GameSpec<MemoryBoard> {
  const MemorySpec();

  @override
  HarbouqGame get game => HarbouqGame.memory;

  @override
  MemoryBoard parse(Map<String, dynamic> json) => MemoryBoard.fromJson(json);

  @override
  Widget build(BuildContext context, MemoryBoard challenge, ChallengeHandle handle) =>
      _MemoryView(key: ValueKey(challenge.id), board: challenge, handle: handle);
}

class _MemoryView extends StatefulWidget {
  const _MemoryView({super.key, required this.board, required this.handle});
  final MemoryBoard board;
  final ChallengeHandle handle;

  @override
  State<_MemoryView> createState() => _MemoryViewState();
}

class _MemoryViewState extends State<_MemoryView> {
  late final _cards = widget.board.deal();
  final _matched = <int>{};
  final _open = <int>[];
  int _misses = 0;
  bool _done = false;
  Timer? _flipBack;

  @override
  void dispose() {
    _flipBack?.cancel();
    super.dispose();
  }

  void _flip(int i) {
    if (_done || widget.handle.answered || _matched.contains(i) || _open.contains(i) || _open.length == 2) return;
    Sfx.instance.tap();
    setState(() => _open.add(i));
    if (_open.length < 2) return;
    final [a, b] = _open;
    if (_cards[a] == _cards[b]) {
      Sfx.instance.play(Sound.pop);
      setState(() {
        _matched.addAll(_open);
        _open.clear();
      });
      if (_matched.length == _cards.length) _finish(true);
      return;
    }
    _misses++;
    if (_misses > widget.board.misses) {
      _finish(false);
      return;
    }
    _flipBack = Timer(const Duration(milliseconds: 750), () {
      if (mounted) setState(_open.clear);
    });
  }

  void _finish(bool won) {
    _done = true;
    widget.handle.answer(won);
  }

  @override
  Widget build(BuildContext context) {
    final answered = widget.handle.answered, painted = Thing.allPainted(widget.board.pictures);
    final missed = _open.length == 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 2),
        BoardBar(label: 'الأزواج', found: _matched.length ~/ 2, of: widget.board.pictures.length, left: max(0, widget.board.misses - _misses)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            // The whole board is in sight, under the bar. On short phones the
            // cards are smaller, or there is one more column.
            const gap = 8.0;
            final room = max(220.0, widget.handle.room - BoardBar.high - 14);
            double cell(int columns) {
              final rows = (_cards.length / columns).ceil();
              return min((box.maxWidth - (columns - 1) * gap) / columns, (room - (rows - 1) * gap) / rows);
            }

            final usual = _cards.length <= 12 ? 3 : 4, columns = cell(usual + 1) > cell(usual) ? usual + 1 : usual;
            final side = min(cell(columns), 116.0);
            return Center(
              child: SizedBox(
                width: columns * side + (columns - 1) * gap,
                child: Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final (i, picture) in _cards.indexed)
                      SizedBox.square(
                        dimension: side,
                        child: _Card(
                          picture: Thing(picture, size: side * .6, painted: painted),
                          side: _matched.contains(i)
                              ? CardSide.matched
                              : _open.contains(i)
                              ? (missed ? CardSide.missed : CardSide.open)
                              : answered
                              ? CardSide.open
                              : CardSide.back,
                          onTap: () => _flip(i),
                        ),
                      ).animate(delay: (30 * i).ms).fadeIn(duration: 120.ms).scale(begin: const Offset(.5, .5), duration: 280.ms, curve: Curves.easeOutBack),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// A card that turns over in the air. When both of a pair lie open, they jump
/// for joy or shake their heads.
class _Card extends StatefulWidget {
  const _Card({required this.picture, required this.side, required this.onTap});
  final Widget picture;
  final CardSide side;
  final VoidCallback onTap;

  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> with TickerProviderStateMixin {
  static const _color = Color(0xFF6A3FC4), _turning = Duration(milliseconds: 320);
  late final _turn = AnimationController(vsync: this, duration: _turning, value: widget.side == CardSide.back ? 0 : 1);

  /// What comes of it, from when the second one begins to turn.
  late final _outcome = AnimationController(vsync: this, duration: _turning * 2.2);
  static const _known = 1 / 2.2;

  @override
  void didUpdateWidget(_Card old) {
    super.didUpdateWidget(old);
    if (old.side == widget.side) return;
    widget.side == CardSide.back ? _turn.reverse() : _turn.forward();
    if (widget.side.tint != null) _outcome.forward(from: 0);
  }

  @override
  void dispose() {
    _turn.dispose();
    _outcome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: widget.onTap,
    child: AnimatedBuilder(
      animation: Listenable.merge([_turn, _outcome]),
      child: Align(alignment: const Alignment(0, -.32), child: widget.picture),
      builder: (_, picture) {
        final t = Curves.easeInOut.transform(_turn.value), open = t > .5;
        final after = ((_outcome.value - _known) / (1 - _known)).clamp(0.0, 1.0), known = widget.side.tint != null && after > 0;
        final matched = known && widget.side == CardSide.matched;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..translateByDouble(known && !matched ? 5 * sin(5 * pi * after) * (1 - after) : 0, 0, 0, 1)
            ..scaleByDouble(matched ? 1 + .12 * sin(pi * after) : 1, matched ? 1 + .12 * sin(pi * after) : 1, 1, 1)
            ..setEntry(3, 2, .0018)
            ..rotateY((open ? t - 1 : t) * pi),
          child: CustomPaint(
            painter: SmallCardPainter(
              _color,
              !open
                  ? CardSide.back
                  : known
                  ? widget.side
                  : CardSide.open,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                if (open) picture!,
                if (matched)
                  PositionedDirectional(
                    top: -5,
                    start: -5,
                    child: Transform.scale(
                      scale: Curves.easeOutBack.transform(after),
                      child: Medal.icon(Icons.check_rounded, size: 30, look: SlabLook.right),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
