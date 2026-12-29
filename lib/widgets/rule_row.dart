import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'medal.dart';
import 'slab.dart';

/// The rules of a game, one below the other. All of them start on one line.
class RuleList extends StatelessWidget {
  const RuleList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children);
}

/// One rule of a game: its number on a coin, or a sign for it, and what it says.
class RuleRow extends StatelessWidget {
  const RuleRow(this.text, {super.key, this.number = 1, this.icon, this.look = SlabLook.gold, this.size = 19, this.color = AppColors.cream});
  final String text;
  final int number;
  final IconData? icon;
  final SlabLook look;

  /// How big its letters are.
  final double size;

  /// What it is written in: cream, or ink on paper.
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        icon == null ? Medal.text('$number', size: 30, look: look) : Medal.icon(icon!, size: 34, look: look),
        Flexible(
          child: Text(
            text,
            style: AppText.body.copyWith(fontSize: size, height: 1.35, color: color),
          ),
        ),
      ],
    ),
  );
}
