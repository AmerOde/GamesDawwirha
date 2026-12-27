import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';

/// One ذاكرتك حديد؟ board: pairs of pictures face down. Match them all before
/// the time runs out, with no more than [misses] wrong flips.
class MemoryBoard extends HarbouqChallenge {
  MemoryBoard({required this.id, required this.pictures, required this.misses, required this.explanation});

  factory MemoryBoard.fromJson(Map<String, dynamic> j) {
    final pictures = j.texts('pictures');
    must(pictures.length >= 2, '${pictures.length} pictures');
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
    final answered = widget.handle.answered;
    final baseCols = _cards.length <= 12 ? 3 : 4;
    final left = widget.board.misses - _misses;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          answered ? '' : 'غلطات مسموحة: ${max(0, left)}',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: left <= 1 ? AppColors.coral : AppColors.gold),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            // Fit the whole board on screen: short phones get smaller cards, or
            // one more column, so no row hides under حربوق or needs scrolling.
            final room = max(220.0, MediaQuery.sizeOf(context).height - 300);
            double cell(int c) {
              final rows = (_cards.length / c).ceil();
              final byWidth = (min(box.maxWidth, c * 104.0) - (c - 1) * 8) / c;
              final byHeight = (room - (rows - 1) * 8) / rows;
              return min(byWidth, byHeight);
            }

            final cols = cell(baseCols + 1) > cell(baseCols) ? baseCols + 1 : baseCols;
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: cols * cell(cols) + (cols - 1) * 8),
                child: GridView.count(
                  crossAxisCount: cols,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    for (var i = 0; i < _cards.length; i++)
                      _Card(
                        picture: _cards[i],
                        faceUp: answered || _matched.contains(i) || _open.contains(i),
                        matched: _matched.contains(i),
                        onTap: () => _flip(i),
                      ).animate(delay: (30 * i).ms).fadeIn().scale(begin: const Offset(.7, .7)),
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

class _Card extends StatelessWidget {
  const _Card({required this.picture, required this.faceUp, required this.matched, required this.onTap});
  final String picture;
  final bool faceUp;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => AnimatedBuilder(
          animation: a,
          child: child,
          builder: (_, c) => Transform(alignment: Alignment.center, transform: Matrix4.identity()..scaleByDouble(a.value, 1, 1, 1), child: c),
        ),
        child: Container(
          key: ValueKey(faceUp),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: faceUp ? (matched ? const Color(0xFFD9F7F0) : AppColors.cream) : const Color(0xFF4A2868),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: matched ? AppColors.turquoise : AppColors.gold, width: 2.5),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .3), offset: const Offset(0, 3))],
          ),
          child: faceUp
              ? FittedBox(child: Text(picture, style: const TextStyle(fontSize: 40)))
              : Text('؟', style: AppText.big.copyWith(fontSize: 30, color: AppColors.gold)),
        ),
      ),
    );
  }
}
