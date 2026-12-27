import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../suspects.dart';

/// One مين الكذّاب؟ puzzle: a short story, three or four statements, and
/// exactly one of them is a lie.
class LiarPuzzle extends HarbouqChallenge {
  LiarPuzzle({
    required this.id,
    required this.story,
    required this.statements,
    required this.liar,
    required this.explanation,
    required this.hints,
    this.hard = false,
  });

  factory LiarPuzzle.fromJson(Map<String, dynamic> j) {
    final statements = [for (final s in j.objects('suspects')) (who: Suspect.byId(s.text('who')), says: s.text('says'))];
    final liar = Suspect.byId(j.text('liar'));
    must(statements.map((s) => s.who).toSet().length == statements.length, 'في واحد مكتوب مرتين');
    must(statements.length > 1 && statements.any((s) => s.who == liar), 'الكذّاب ما قال شي');
    return LiarPuzzle(
      id: j.text('id'),
      story: j.text('story'),
      statements: statements,
      liar: liar,
      explanation: j.text('explanation'),
      hints: j.containsKey('hints') ? j.texts('hints') : const [],
      hard: j['hard'] as bool? ?? false,
    );
  }

  @override
  final String id;
  final String story;
  final List<({Suspect who, String says})> statements;
  final Suspect liar;
  @override
  final String explanation;
  @override
  final List<String> hints;
  @override
  final bool hard;

  /// The statements in a fresh order, so the liar's seat gives nothing away.
  List<({Suspect who, String says})> shuffled([Random? rnd]) => [...statements]..shuffle(rnd);
}

class LiarSpec extends GameSpec<LiarPuzzle> {
  const LiarSpec();

  @override
  HarbouqGame get game => HarbouqGame.liar;

  @override
  LiarPuzzle parse(Map<String, dynamic> json) => LiarPuzzle.fromJson(json);

  @override
  Widget build(BuildContext context, LiarPuzzle challenge, ChallengeHandle handle) => _LiarView(key: ValueKey(challenge.id), puzzle: challenge, handle: handle);
}

class _LiarView extends StatefulWidget {
  const _LiarView({super.key, required this.puzzle, required this.handle});
  final LiarPuzzle puzzle;
  final ChallengeHandle handle;

  @override
  State<_LiarView> createState() => _LiarViewState();
}

class _LiarViewState extends State<_LiarView> {
  Suspect? _picked;
  late final _order = widget.puzzle.shuffled();

  void _pick(Suspect s) {
    if (widget.handle.answered) return;
    Sfx.instance.tap();
    setState(() => _picked = s);
    widget.handle.answer(s == widget.puzzle.liar);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.puzzle;
    final answered = widget.handle.answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The story, on a note card.
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold, width: 2.5),
          ),
          child: Text(p.story, style: AppText.body.copyWith(color: AppColors.ink, fontSize: 17, height: 1.5)),
        ).animate().fadeIn().slideY(begin: -.15),
        const SizedBox(height: 10),
        Text(
          answered ? '' : 'اضغط على الكذّاب 👇',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: AppColors.gold),
        ),
        const SizedBox(height: 6),
        for (final (i, s) in _order.indexed) ...[
          _StatementCard(
            who: s.who,
            says: s.says,
            state: !answered
                ? _CardState.idle
                : s.who == p.liar
                ? _CardState.liar
                : s.who == _picked
                ? _CardState.wrongPick
                : _CardState.cleared,
            onTap: () => _pick(s.who),
          ).animate(delay: (120 * i).ms).fadeIn().slideX(begin: .15),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

enum _CardState { idle, liar, wrongPick, cleared }

class _StatementCard extends StatelessWidget {
  const _StatementCard({required this.who, required this.says, required this.state, required this.onTap});
  final Suspect who;
  final String says;
  final _CardState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      _CardState.idle => AppColors.gold.withValues(alpha: .7),
      _CardState.liar => AppColors.coral,
      _CardState.wrongPick => AppColors.sand,
      _CardState.cleared => Colors.white24,
    };
    Widget card = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A2868), Color(0xFF2E1846)]),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border, width: state == _CardState.liar ? 3.5 : 2.5),
          boxShadow: [if (state == _CardState.liar) BoxShadow(color: AppColors.coral.withValues(alpha: .5), blurRadius: 16)],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SuspectPortrait(suspect: who, size: 62),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(who.name, style: AppText.button.copyWith(fontSize: 17, color: AppColors.gold)),
                      const Spacer(),
                      if (state == _CardState.liar)
                        Text(
                          '🤥 الكذّاب',
                          style: AppText.small.copyWith(color: AppColors.coral, fontWeight: FontWeight.w800),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('«$says»', style: AppText.body.copyWith(fontSize: 16, height: 1.45)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (state == _CardState.wrongPick) card = card.animate().shakeX(hz: 5, amount: 5, duration: 450.ms);
    if (state == _CardState.cleared) card = Opacity(opacity: .55, child: card);
    return card;
  }
}
