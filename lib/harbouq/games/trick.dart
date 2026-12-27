import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../content/content_file.dart';
import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../engine/game_spec.dart';
import '../harbouq_game.dart';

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
    final grid = _order.every((o) => o.length <= 14);
    final buttons = [
      for (final (i, o) in _order.indexed)
        _OptionButton(
          text: o,
          state: !answered
              ? _OptState.idle
              : o == q.answer
              ? _OptState.right
              : o == _picked
              ? _OptState.wrongPick
              : _OptState.dimmed,
          onTap: () => _pick(o),
        ).animate(delay: (90 * i).ms).fadeIn().scale(begin: const Offset(.9, .9)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.gold, width: 2.5),
          ),
          child: Column(
            children: [
              if (q.emoji.isNotEmpty) ...[Text(q.emoji, style: const TextStyle(fontSize: 46)), const SizedBox(height: 6)],
              Text(
                q.question,
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(color: AppColors.ink, fontSize: 19, height: 1.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ).animate().fadeIn().slideY(begin: -.15),
        const SizedBox(height: 14),
        if (grid)
          for (var r = 0; r < buttons.length; r += 2) ...[
            Row(
              children: [
                Expanded(child: buttons[r]),
                const SizedBox(width: 10),
                Expanded(child: r + 1 < buttons.length ? buttons[r + 1] : const SizedBox()),
              ],
            ),
            const SizedBox(height: 10),
          ]
        else
          for (final b in buttons) ...[b, const SizedBox(height: 10)],
      ],
    );
  }
}

enum _OptState { idle, right, wrongPick, dimmed }

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.text, required this.state, required this.onTap});
  final String text;
  final _OptState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, border, ink) = switch (state) {
      _OptState.right => (AppColors.turquoise, Colors.white, AppColors.ink),
      _OptState.wrongPick => (AppColors.coral, Colors.white, Colors.white),
      _ => (const Color(0xFF3E2160), AppColors.gold.withValues(alpha: .75), AppColors.cream),
    };
    Widget b = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        constraints: const BoxConstraints(minHeight: 64),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border, width: 2.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .3), offset: const Offset(0, 4)),
            if (state == _OptState.right) BoxShadow(color: AppColors.turquoise.withValues(alpha: .5), blurRadius: 16),
          ],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.button.copyWith(fontSize: 18, color: ink, height: 1.3),
        ),
      ),
    );
    if (state == _OptState.wrongPick) b = b.animate().shakeX(hz: 5, amount: 5, duration: 450.ms);
    if (state == _OptState.dimmed) b = Opacity(opacity: .45, child: b);
    return b;
  }
}
