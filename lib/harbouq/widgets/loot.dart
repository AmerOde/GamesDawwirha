import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/slab.dart';

/// Something that is won: its picture and how much of it.
class Loot extends StatelessWidget {
  const Loot({super.key, this.look = SlabLook.violet, this.art, this.head, required this.text});
  final SlabLook look;
  final String? art;

  /// In place of [art].
  final Widget? head;
  final String text;

  @override
  Widget build(BuildContext context) => Slab(
    look: look,
    radius: 15,
    depth: 4,
    padding: const EdgeInsetsDirectional.fromSTEB(7, 3, 10, 3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        SizedBox(
          height: 29,
          child: Center(widthFactor: 1, child: head ?? Image.asset(art!, height: 28, filterQuality: FilterQuality.medium)),
        ),
        Text(text, style: AppText.button.copyWith(fontSize: 16.5, color: look.text)),
      ],
    ),
  );
}
