import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../features/host/salloum.dart' show SpeechBubble;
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

  String get asset => 'assets/images/harbouq/harbouq_$file.webp';
}

/// حربوق on screen, gently bobbing; livelier when he is pleased.
class Harbouq extends StatelessWidget {
  const Harbouq({super.key, this.mood = HarbouqMood.normal, this.size = 140});

  final HarbouqMood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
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
                child: Image.asset(
                  mood.asset,
                  key: ValueKey(mood),
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  cacheHeight: px,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              )
              .animate(key: ValueKey(lively), onPlay: (c) => c.repeat(reverse: true))
              .moveY(begin: 0, end: lively ? -7 : -3, duration: lively ? 400.ms : 1500.ms, curve: Curves.easeInOut),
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

/// حربوق in his ring and what he has to say beside him.
class HarbouqRow extends StatelessWidget {
  const HarbouqRow({super.key, required this.mood, required this.line, this.size = 98, this.below});
  final HarbouqMood mood;
  final String line;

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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: SpeechBubble(key: ValueKey(line), text: line, tailOnRight: false, maxWidth: 400),
            ),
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
