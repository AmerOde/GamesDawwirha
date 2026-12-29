import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/game_icon.dart';
import '../../widgets/ink_stamp.dart';
import '../../widgets/medal.dart';
import '../../widgets/show_title.dart';
import '../../widgets/slab.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../suspects.dart';
import '../widgets/note_card.dart';
import '../widgets/testimony.dart';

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
        NoteCard(
          color: const Color(0xFFD9404F),
          label: 'القصة',
          art: GameArt.magnifier,
          child: Text(
            p.story,
            style: AppText.body.copyWith(color: AppColors.ink, fontSize: 18, height: 1.45, fontWeight: FontWeight.w800),
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: -.15, curve: Curves.easeOutBack),
        // Once it is known there is nothing to ask, and less room.
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          child: answered
              ? const SizedBox(width: double.infinity, height: 10)
              : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: SizedBox(height: 26, child: Center(child: ShowTitle('مين فيهم الكذّاب؟', size: 21))),
                ),
        ),
        for (final (i, s) in _order.indexed) ...[
          _StatementCard(
            key: s.who == p.liar ? widget.handle.place : null,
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
          ).animate(delay: (120 * i).ms).fadeIn(duration: 200.ms).slideX(begin: .15, curve: Curves.easeOutBack),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

enum _CardState { idle, liar, wrongPick, cleared }

/// Someone's file: the photo, the name, and what they swear to.
class _StatementCard extends StatelessWidget {
  const _StatementCard({super.key, required this.who, required this.says, required this.state, required this.onTap});
  final Suspect who;
  final String says;
  final _CardState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final liar = state == _CardState.liar, quiet = state == _CardState.cleared || state == _CardState.wrongPick;
    final card = Stack(
      clipBehavior: Clip.none,
      children: [
        Testimony(
          photo: SuspectPhoto(suspect: who, size: Testimony.size, dim: quiet),
          name: who.name,
          says: says,
          color: liar ? Colors.white : AppColors.gold,
          look: liar ? SlabLook.wrong : SlabLook.violet,
          rim: liar ? AppColors.gold : null,
          quiet: quiet,
          onTap: state == _CardState.idle ? onTap : null,
        ),
        if (liar)
          PositionedDirectional(
            top: -7,
            end: 8,
            child: Transform.rotate(
              angle: -.12,
              child: const InkStamp('كذّاب!', size: 24),
            ).animate(delay: 250.ms).fadeIn(duration: 90.ms).scale(begin: const Offset(2.4, 2.4), curve: Curves.easeInCubic, duration: 220.ms),
          ),
        if (state == _CardState.wrongPick)
          PositionedDirectional(
            top: -6,
            start: -4,
            child: Medal.icon(Icons.close_rounded, size: 34, look: SlabLook.wrong).animate().scale(curve: Curves.easeOutBack),
          ),
      ],
    );
    return state == _CardState.wrongPick ? card.animate().shakeX(hz: 5, amount: 5, duration: 450.ms) : card;
  }
}
