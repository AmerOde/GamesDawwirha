import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme.dart';
import '../../features/host/salloum.dart' show Talk;
import '../../widgets/art_image.dart';
import '../../widgets/fit.dart';
import '../../widgets/juice.dart';
import '../../widgets/medal.dart';
import '../../widgets/slab.dart';

/// حربوق's faces, cut from his expression sheet.
enum HarbouqMood {
  /// Full figure with the magnifying glass; his "home" pose.
  normal('normal'),
  thinking('thinking'),

  /// Wink and a pointing finger: confident, a little cheeky.
  win('win'),
  shocked('shocked'),
  investigate('investigate'),
  laugh('laugh'),

  /// Light-bulb moment: a smart answer.
  idea('idea'),

  /// Pointing: "look here!", for a hint.
  point('point'),

  /// Facepalm: a wrong answer or a lost level.
  lose('lose'),

  /// Thumbs up: encouragement.
  cheer('cheer');

  const HarbouqMood(this.file);
  final String file;

  /// How he takes an answer, for [NightBackground.ahead].
  static List<ImageProvider> get reactions => [
    for (final mood in const [cheer, win, lose, laugh, shocked, point, idea]) smallArtOf(mood.asset),
  ];

  String get asset => 'assets/images/harbouq/harbouq_$file.webp';
}

/// حربوق on screen, gently bobbing; livelier when he is pleased.
class Harbouq extends StatelessWidget {
  const Harbouq({super.key, this.mood = HarbouqMood.normal, this.size = 140});

  final HarbouqMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final lively = mood == HarbouqMood.win || mood == HarbouqMood.laugh || mood == HarbouqMood.cheer;
    return SizedBox.square(
      dimension: size,
      child:
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: Tween(begin: .85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.elasticOut)),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: SoftImage(
              artFor(context, mood.asset, high: size),
              key: ValueKey(mood),
              width: size,
              height: size,
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
            ),
          ).restless(
            key: ValueKey(lively),
            (a) => a.moveY(begin: 0, end: lively ? -7 : -3, duration: lively ? 400.ms : 1500.ms, curve: Curves.easeInOut),
          ),
    );
  }
}

/// حربوق looking out of a golden ring: his head and hands are in front of it,
/// the rest of him behind it. For when he is small and speaks from the side.
class HarbouqMedal extends StatelessWidget {
  const HarbouqMedal({super.key, required this.mood, this.size = 100});
  final HarbouqMood mood;

  /// How high all of it is. The ring takes most of that.
  final double size;

  static const _ring = .84, _look = SlabLook(light: Color(0xFFFFC46B), face: Color(0xFFF08A24), side: Color(0xFF8E3B0B));

  @override
  Widget build(BuildContext context) {
    final ring = size * _ring;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Medal(size: ring, core: _look),
          ClipPath(
            clipper: const _LookingOut(ring: _ring),
            child: Padding(
              // Lower than the hole of the ring: he bobs, and is cut off there.
              padding: EdgeInsets.only(bottom: size * .03),
              child: Harbouq(mood: mood, size: size * .9),
            ),
          ),
        ],
      ),
    );
  }
}

/// All that is above the middle of the ring, and below that only what is in it.
class _LookingOut extends CustomClipper<Path> {
  const _LookingOut({required this.ring});
  final double ring;

  @override
  Path getClip(Size size) {
    final r = size.width / .9 * ring / 2, middle = Offset(size.width / 2, size.height - r), hole = r * .77;
    return Path()
      ..moveTo(-size.width, -size.height)
      ..lineTo(size.width * 2, -size.height)
      ..lineTo(size.width * 2, middle.dy - r * .9)
      ..lineTo(middle.dx + hole, middle.dy)
      ..arcTo(Rect.fromCircle(center: middle, radius: hole), 0, pi, false)
      ..lineTo(-size.width, middle.dy - r * .9)
      ..close();
  }

  @override
  bool shouldReclip(_LookingOut old) => old.ring != ring;
}

/// حربوق where there is hardly room for him: a small ring at the side, and
/// what he says in no more than two lines.
class HarbouqStrip extends StatelessWidget {
  const HarbouqStrip({super.key, required this.mood, required this.line, this.below});
  final HarbouqMood mood;
  final String line;

  /// Something beside him, such as a button.
  final Widget? below;

  static const high = 54.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: high,
    child: Row(
      spacing: 7,
      children: [
        ?below,
        Expanded(
          child: Slab(
            look: SlabLook.paper,
            radius: 15,
            depth: 3,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: SizedBox(
              height: high - 9,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: FitText(
                    line,
                    key: ValueKey(line),
                    style: AppText.body.copyWith(fontSize: 15.5, height: 1.25, color: AppColors.ink),
                  ),
                ),
              ),
            ),
          ),
        ),
        HarbouqMedal(mood: mood, size: high),
      ],
    ),
  );
}

/// حربوق in his ring and what he has to say beside him.
class HarbouqRow extends StatelessWidget {
  const HarbouqRow({super.key, required this.mood, required this.line, this.size = 98, this.below, this.delay = Duration.zero});
  final HarbouqMood mood;
  final String line;

  /// How long until he starts to talk, where he comes on later.
  final Duration delay;

  /// How big the ring is, with him in it.
  final double size;

  /// Something that hangs on the ring, such as a button.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final portrait = HarbouqMedal(mood: mood, size: size);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: below == null ? 0 : 16),
            child: Talk(line, tailOnRight: false, delay: delay),
          ),
        ),
        const SizedBox(width: 4),
        if (below case final below?)
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Padding(padding: const EdgeInsets.only(bottom: 28), child: portrait),
              below,
            ],
          )
        else
          portrait,
      ],
    );
  }
}
