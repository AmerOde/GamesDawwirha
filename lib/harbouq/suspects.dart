import 'package:flutter/material.dart';

import '../widgets/art_image.dart';
import '../widgets/paper.dart';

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

  static Suspect byId(String id) => values.firstWhere((s) => s.id == id, orElse: () => throw FormatException('ما في واحد اسمه "$id"'));
}

/// A photo of a suspect, on thick white paper.
class SuspectPhoto extends StatelessWidget {
  const SuspectPhoto({super.key, required this.suspect, this.size = 64, this.dim = false});
  final Suspect suspect;
  final double size;

  /// They are not under suspicion any more.
  final bool dim;

  @override
  Widget build(BuildContext context) => PaperPhoto(
    size: size,
    dim: dim,
    child: Image(
      image: artFor(context, suspect.asset, wide: size),
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    ),
  );
}
