import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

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

  /// Light-bulb moment: a hint, or a smart answer.
  idea('idea'),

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
