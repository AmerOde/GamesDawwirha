import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';

/// One اربطها ببعض board: things on one side, what goes with each on the
/// other. Link them all with no more than [mistakes] wrong links.
class ConnectBoard extends HarbouqChallenge {
  ConnectBoard({required this.id, required this.title, required this.pairs, required this.mistakes, required this.explanation});

  factory ConnectBoard.fromJson(Map<String, dynamic> j) {
    final pairs = [for (final p in List<List>.from(j['pairs'] as List)) (a: p[0] as String, b: p[1] as String)];
    must(pairs.length >= 2, '${pairs.length} pairs');
    must({for (final p in pairs) p.a}.length == pairs.length && {for (final p in pairs) p.b}.length == pairs.length, 'a thing with two partners');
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

class _ConnectView extends StatefulWidget {
  const _ConnectView({super.key, required this.board, required this.handle});
  final ConnectBoard board;
  final ChallengeHandle handle;

  @override
  State<_ConnectView> createState() => _ConnectViewState();
}

class _ConnectViewState extends State<_ConnectView> {
  late final _bs = widget.board.shuffledB();

  /// Linked pairs: index in [pairs] → link number, for its colour.
  final _linked = <int, int>{};
  int? _pickA;
  String? _pickB;
  int _mistakes = 0;
  bool _done = false;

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
    setState(() => _pickA = _pickB = null);
    if (_mistakes > widget.board.mistakes) {
      _done = true;
      widget.handle.answer(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pairs = widget.board.pairs;
    final answered = widget.handle.answered;
    // Once answered, every link shows; the ones the player missed in grey.
    Color? colorOfPair(int i) {
      final n = _linked[i];
      if (n != null) return _linkColors[n % _linkColors.length];
      return answered ? Colors.white38 : null;
    }

    final left = widget.board.mistakes - _mistakes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold, width: 2.5),
          ),
          child: Text(
            widget.board.title,
            textAlign: TextAlign.center,
            style: AppText.button.copyWith(fontSize: 19, color: AppColors.ink),
          ),
        ).animate().fadeIn().slideY(begin: -.15),
        const SizedBox(height: 6),
        Text(
          answered ? '' : 'غلطات مسموحة: ${max(0, left)}',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: left <= 0 ? AppColors.coral : AppColors.gold),
        ),
        const SizedBox(height: 8),
        for (var r = 0; r < pairs.length; r++) ...[
          Row(
            children: [
              Expanded(
                child: _Chip(text: pairs[r].a, selected: _pickA == r, link: colorOfPair(r), onTap: () => _tapA(r)),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.more_horiz_rounded, color: Colors.white30),
              const SizedBox(width: 6),
              Expanded(
                child: _Chip(text: _bs[r], selected: _pickB == _bs[r], link: colorOfPair(_pairOfB(_bs[r])), onTap: () => _tapB(_bs[r])),
              ),
            ],
          ).animate(delay: (80 * r).ms).fadeIn().slideX(begin: .1),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.selected, required this.link, required this.onTap});
  final String text;
  final bool selected;

  /// The colour of its link once linked (or shown), else null.
  final Color? link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final emojiOnly = text.runes.every((r) => r > 0x2000);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 62,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: link ?? (selected ? AppColors.gold : const Color(0xFF3E2160)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected || link != null ? Colors.white : AppColors.gold.withValues(alpha: .75), width: 2.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .3), offset: const Offset(0, 3)),
            if (selected) BoxShadow(color: AppColors.gold.withValues(alpha: .6), blurRadius: 14),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: emojiOnly
                ? const TextStyle(fontSize: 34)
                : AppText.button.copyWith(fontSize: 18, color: selected || link != null ? AppColors.ink : AppColors.cream),
          ),
        ),
      ),
    );
  }
}
