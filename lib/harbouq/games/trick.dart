import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../widgets/answer_slab.dart';
import '../../widgets/game_icon.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';
import '../widgets/note_card.dart';
import '../widgets/thing.dart';

/// A question with two to four answers, one of them right. خدعة حربوق is made
/// of these; تحدي الداهية mixes them with the other games.
class ChoiceQuestion extends HarbouqChallenge {
  ChoiceQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.answer,
    required this.explanation,
    required this.hints,
    this.emoji = '',
    this.hard = false,
  });

  factory ChoiceQuestion.fromJson(Map<String, dynamic> j) {
    final options = j.texts('options');
    final answer = j.text('answer');
    must(options.length >= 2 && options.length <= 4, '${options.length} خيارات، والمطلوب من 2 لـ4');
    must(options.contains(answer), 'الجواب مش من الخيارات');
    return ChoiceQuestion(
      id: j.text('id'),
      question: j.text('question'),
      options: options,
      answer: answer,
      explanation: j.text('explanation'),
      hints: j.containsKey('hints') ? j.texts('hints') : const [],
      emoji: j['emoji'] as String? ?? '',
      hard: j['hard'] as bool? ?? false,
    );
  }

  @override
  final String id;
  final String question;
  final List<String> options;

  /// The right option, written exactly as it is in [options].
  final String answer;
  @override
  final String explanation;
  @override
  final List<String> hints;

  /// A picture for the question, shown big above it; may be empty.
  final String emoji;
  @override
  final bool hard;

  /// The options in a fresh order, so the right one has no fixed place.
  List<String> shuffled([Random? rnd]) => [...options]..shuffle(rnd);
}

class TrickSpec extends GameSpec<ChoiceQuestion> {
  const TrickSpec();

  @override
  HarbouqGame get game => HarbouqGame.trick;

  @override
  ChoiceQuestion parse(Map<String, dynamic> json) => ChoiceQuestion.fromJson(json);

  @override
  Widget build(BuildContext context, ChoiceQuestion challenge, ChallengeHandle handle) =>
      ChoiceView(key: ValueKey(challenge.id), question: challenge, handle: handle);
}

class ChoiceView extends StatefulWidget {
  const ChoiceView({super.key, required this.question, required this.handle});
  final ChoiceQuestion question;
  final ChallengeHandle handle;

  @override
  State<ChoiceView> createState() => _ChoiceViewState();
}

class _ChoiceViewState extends State<ChoiceView> {
  String? _picked;
  late final _order = widget.question.shuffled();

  void _pick(String o) {
    if (widget.handle.answered) return;
    Sfx.instance.tap();
    setState(() => _picked = o);
    widget.handle.answer(o == widget.question.answer);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final answered = widget.handle.answered;
    // Short answers sit two by two; long ones get a full row each.
    final columns = _order.every((o) => o.length <= 14) ? 2 : 1;
    Widget option(int i) {
      final o = _order[i];
      return SizedBox(
        key: o == q.answer ? widget.handle.place : null,
        height: 72,
        child: AnswerSlab(
          text: o,
          place: i,
          size: 23,
          state: !answered
              ? AnswerState.open
              : o == q.answer
              ? AnswerState.right
              : o == _picked
              ? AnswerState.wrong
              : AnswerState.passed,
          onTap: () => _pick(o),
        ),
      ).animate(delay: (150 + 90 * i).ms).fadeIn(duration: 160.ms).scale(begin: const Offset(.8, .8), curve: Curves.easeOutBack);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoteCard(
          color: const Color(0xFF7A45D8),
          label: 'السؤال',
          art: GameArt.topHat,
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 14),
          child: Column(
            children: [
              if (q.emoji.isNotEmpty) ...[
                Thing(q.emoji, size: 78).animate(delay: 150.ms).scale(curve: Curves.elasticOut, duration: 800.ms),
                const SizedBox(height: 8),
              ],
              Text(q.question, textAlign: TextAlign.center, style: AppText.question.copyWith(fontSize: 23, height: 1.4)),
            ],
          ),
        ).animate().fadeIn(duration: 200.ms).slideY(begin: -.15, curve: Curves.easeOutBack),
        const SizedBox(height: 20),
        // The letters stick out of the answers.
        for (var r = 0; r < _order.length; r += columns) ...[
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 5),
            child: Row(spacing: 14, children: [for (var i = r; i < r + columns; i++) Expanded(child: i < _order.length ? option(i) : const SizedBox())]),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
