import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../core/theme.dart';
import 'show_card.dart';
import 'show_title.dart';
import 'slab.dart';

/// A way out of a [GameDialog].
class DialogChoice {
  const DialogChoice(this.label, this.onTap, {this.look = SlabLook.right});

  /// Not what is meant to be pressed.
  const DialogChoice.quiet(this.label, this.onTap) : look = SlabLook.violet;
  final String label;
  final VoidCallback onTap;
  final SlabLook look;
}

/// A question over the game: a card with the [title] on its band, on the paper
/// what there is to say, to see or to fill in, and under that the ways out.
class GameDialog extends StatelessWidget {
  const GameDialog({super.key, required this.title, this.color = const Color(0xFF7A45D8), this.art, this.text, this.child, required this.choices});
  final String title;
  final Color color;

  /// A picture that leans over the corner of the card.
  final String? art;
  final String? text;
  final Widget? child;

  /// The one that is meant comes first.
  final List<DialogChoice> choices;

  static const _art = 70.0;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        child: Padding(
          // The picture sticks out above it.
          padding: const EdgeInsets.only(top: 14, bottom: 10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ShowCard(
                color: color,
                fit: CardFit.hug,
                high: 58,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 11),
                band: Padding(
                  padding: EdgeInsetsDirectional.fromSTEB(14, 0, art == null ? 14 : _art + 8, 2),
                  child: Center(child: ShowTitle.cream(title, size: 28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    if (text case final text?)
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(fontSize: 18, height: 1.45, color: AppColors.ink),
                      ),
                    ?child,
                    Row(
                      spacing: 10,
                      children: [
                        for (final (i, c) in choices.indexed)
                          Expanded(
                            flex: i == 0 ? 6 : 5,
                            child: PressSlab(
                              look: c.look,
                              radius: 18,
                              onTap: c.onTap,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: SizedBox(
                                height: 44,
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(c.label, style: AppText.big.copyWith(fontSize: 22, height: 1.4, color: c.look.text)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (art case final art?)
                PositionedDirectional(
                  top: -12,
                  end: 14,
                  child: IgnorePointer(
                    child: Transform.rotate(
                      angle: -.12,
                      child: Image.asset(art, height: _art, filterQuality: FilterQuality.medium),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  ).animate().scale(begin: const Offset(.8, .8), curve: Curves.easeOutBack, duration: 280.ms);
}

/// A field to write in, on the paper of a [GameDialog] or of any card.
class PaperField extends StatelessWidget {
  const PaperField({
    super.key,
    required this.controller,
    required this.hint,
    this.lines = 1,
    this.autofocus = false,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String hint;
  final int lines;
  final bool autofocus;
  final int? maxLength;
  final ValueChanged<String>? onChanged, onSubmitted;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color color, double wide) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: wide),
    );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLength: maxLength,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 1,
      cursorColor: AppColors.ink,
      style: (lines == 1 ? AppText.body : AppText.small).copyWith(color: AppColors.ink),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        hintText: hint,
        hintStyle: AppText.small.copyWith(color: const Color(0xFF9A8AA8)),
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        enabledBorder: edge(const Color(0xFFC99A5A), 2),
        focusedBorder: edge(const Color(0xFF7A45D8), 2.5),
      ),
    );
  }
}
