import 'package:flutter/material.dart';

import '../widgets/art_image.dart';
import '../widgets/paper.dart';

/// The people of the neighbourhood who keep turning up in حربوق's puzzles.
/// The first four never look innocent.
enum Suspect {
  abuSalem('abu_salem', 'أبو سالم'),
  abuRashid('abu_rashid', 'أبو راشد'),
  abuNasser('abu_nasser', 'أبو ناصر'),
  abuFaisal('abu_faisal', 'أبو فيصل'),

  khaled('khaled', 'خالد', face: '01', back: Color(0xFF2B78D6)),
  noura('noura', 'نورة', she: true, face: '02', back: Color(0xFFD9822B)),
  abuFahad('abu_fahad', 'أبو فهد', face: '03', back: Color(0xFF1590A8)),
  sara('sara', 'سارة', she: true, face: '04', back: Color(0xFF2E9A6B)),
  majed('majed', 'ماجد', face: '05', back: Color(0xFFC9591C)),
  reem('reem', 'ريم', she: true, face: '06', back: Color(0xFF3F8FC4)),
  saud('saud', 'سعود', face: '07', back: Color(0xFF7342CE)),
  hind('hind', 'هند', she: true, face: '08', back: Color(0xFFD9A02B)),
  yousef('yousef', 'يوسف', face: '09', back: Color(0xFF2E9A44)),
  lulwa('lulwa', 'لولوة', she: true, face: '10', back: Color(0xFF1590A8)),
  badr('badr', 'بدر', face: '11', back: Color(0xFFB2324C)),
  dana('dana', 'دانة', she: true, face: '12', back: Color(0xFF4C46C4));

  const Suspect(this.id, this.name, {this.she = false, this.face, this.back});

  /// Key used in content files.
  final String id;
  final String name;

  /// «كانت», not «كان».
  final bool she;

  /// The number of the portrait, for those who have no photo of their own, and
  /// the color behind it.
  final String? face;
  final Color? back;

  String get asset => face == null ? 'assets/images/harbouq/suspects/suspect_$id.webp' : 'assets/images/avatars/avatar_$face.webp';

  /// The four with the bad conscience.
  static const usual = [abuSalem, abuRashid, abuNasser, abuFaisal];

  /// Everybody but the two behind the mask. What the game makes up about
  /// somebody, that they lied or took something, is about one of these: it
  /// should neither give the two away nor say anything that is not so.
  static final others = [
    for (final s in values)
      if (s != abuNasser && s != badr) s,
  ];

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
    child: FaceOf(suspect, size: size),
  );
}

/// Only the picture in it: it fills its box.
class FaceOf extends StatelessWidget {
  const FaceOf(this.who, {super.key, required this.size});
  final Suspect who;

  /// About how big it is shown.
  final double size;

  @override
  Widget build(BuildContext context) {
    if (who.back == null) {
      return Image(
        image: artFor(context, who.asset, wide: size),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(who.back, Colors.white, .28)!, who.back!]),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: size * .06),
        child: Image(
          image: artFor(context, who.asset, high: size),
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
