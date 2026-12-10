import 'package:flutter/material.dart';

import '../core/theme.dart';

/// The neighbourhood regulars who keep turning up in حربوق's puzzles.
enum Suspect {
  abuSalem('abu_salem', 'أبو سالم'),
  abuRashid('abu_rashid', 'أبو راشد'),
  abuNasser('abu_nasser', 'أبو ناصر'),
  abuFaisal('abu_faisal', 'أبو فيصل');

  const Suspect(this.id, this.name);

  /// Key used in content files.
  final String id;
  final String name;

  String get asset => 'assets/images/harbouq/suspects/suspect_$id.webp';

  static Suspect byId(String id) => values.firstWhere((s) => s.id == id, orElse: () => throw FormatException('Unknown suspect "$id"'));
}

/// A suspect's portrait in a gold-rimmed rounded frame.
class SuspectPortrait extends StatelessWidget {
  const SuspectPortrait({super.key, required this.suspect, this.size = 64});
  final Suspect suspect;
  final double size;

  @override
  Widget build(BuildContext context) {
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .24),
        border: Border.all(color: AppColors.gold, width: 2.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .2),
        child: Image.asset(suspect.asset, fit: BoxFit.cover, cacheWidth: px),
      ),
    );
  }
}
