import 'dart:math';

import 'package:flutter/material.dart';

import '../../../content/items.dart';
import '../../../widgets/art_image.dart';
import '../../../widgets/game_icon.dart';
import '../../../widgets/wheel_ring.dart';
import '../../host/salloum.dart';

export '../../../widgets/wheel_ring.dart' show WheelLights, WheelMotion;

/// The same dares, those of one kind as far from each other as it goes.
List<DareItem> apart(List<DareItem> dares) {
  final kinds = <String, List<DareItem>>{};
  for (final d in dares) {
    (kinds[d.kind ?? d.emoji] ??= []).add(d);
  }
  final most = kinds.values.toList()..sort((a, b) => b.length.compareTo(a.length));
  // The biggest kind first, on every other place. Then what is left in between.
  final all = List<DareItem?>.filled(dares.length, null);
  for (final (i, d) in most.expand((k) => k).indexed) {
    final half = (dares.length + 1) ~/ 2;
    all[i < half ? 2 * i : 2 * (i - half) + 1] = d;
  }
  return all.nonNulls.toList();
}

/// A dare's picture: that of its kind, or else its emoji.
class DarePicture extends StatelessWidget {
  const DarePicture(this.dare, {super.key, required this.size});
  final DareItem dare;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    // The picture takes the whole box, an emoji a bit less. It is always read
    // in one size: with another size in every frame of its flight, it would be
    // read again each time, and not be there meanwhile.
    child: FittedBox(
      child: GameArt.dare(dare.kind) == null
          ? Text(dare.emoji, style: const TextStyle(fontSize: 100))
          : GameIcon(emoji: dare.emoji, asset: GameArt.dare(dare.kind), size: 110),
    ),
  );
}

/// عجلة الحكم: the ring with the dares in it, the pointer, and سلّوم in the
/// middle.
class DareWheel extends StatelessWidget {
  const DareWheel({super.key, required this.width, required this.dares, required this.motion, this.mood});

  final double width;

  /// One to a slice, clockwise.
  final List<DareItem> dares;
  final WheelMotion motion;

  /// How سلّوم looks. Until he is there, null.
  final HostMood? mood;

  static const size = WheelRing.size, aspect = WheelRing.aspect;
  static const hub = WheelRing.hub, radius = WheelRing.radius;

  /// The tip of the pointer.
  static const tip = Offset(484.3, 677 - 330);

  static const pictureSize = WheelRing.pictureSize;
  static Offset place(double angle) => WheelRing.place(angle);

  /// The picture of سلّوم in the middle, at the size it is shown.
  static ImageProvider face(HostMood mood) => artOf(mood.asset, high: 460);

  static const _medal = 166.0, _face = 127.0;

  @override
  Widget build(BuildContext context) => WheelRing(
    width: width,
    motion: motion,
    // The camera goes up to it.
    zoom: 1.5,
    pictures: [for (final d in dares) DarePicture(d, size: pictureSize)],
    front: front(width: width, motion: motion, mood: mood),
  );

  /// What is in front of a wheel so [width]: its pointer, and سلّوم in the
  /// middle.
  static List<Widget> front({required double width, required WheelMotion motion, required HostMood? mood}) => [
    _pointer(width, motion),
    Positioned.fromRect(
      rect: Rect.fromCircle(center: hub, radius: _medal),
      child: WheelArt(GameArt.wheelMedal, wide: 2 * _medal, wheel: width),
    ),
    Positioned.fromRect(
      rect: Rect.fromCircle(center: hub, radius: _face),
      child: _Face(mood, motion: motion),
    ),
  ];

  /// It hangs from the ring, on the middle of its round head.
  static Widget _pointer(double width, WheelMotion motion) {
    const high = 160.0, wide = high * 181 / 266, head = .338;
    final picture = WheelArt(GameArt.wheelPointer, wide: wide, wheel: width);
    Widget lean(Widget child) => AnimatedBuilder(
      animation: motion,
      child: child,
      builder: (_, child) => Transform.rotate(angle: -motion.lean, alignment: const Alignment(0, 2 * head - 1), child: child),
    );
    return Positioned(
      left: hub.dx - wide / 2,
      top: hub.dy - 432 - high * head,
      width: wide,
      height: high,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Transform.translate(
            offset: const Offset(5, 10),
            child: lean(ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x66140A24), BlendMode.srcIn), child: picture)),
          ),
          lean(picture),
        ],
      ),
    );
  }
}

/// سلّوم looks out of the middle of the wheel.
class _Face extends StatelessWidget {
  const _Face(this.mood, {required this.motion});
  final HostMood? mood;
  final WheelMotion motion;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: AnimatedBuilder(
      animation: motion,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => SlideTransition(
          position: Tween(begin: const Offset(0, .7), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
          child: child,
        ),
        child: mood == null
            ? const SizedBox.expand()
            : OverflowBox(
                key: ValueKey(mood),
                alignment: Alignment.topCenter,
                maxHeight: 420,
                maxWidth: 420,
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Image(
                    image: DareWheel.face(mood!),
                    height: 330,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const Text('😎', style: TextStyle(fontSize: 150)),
                  ),
                ),
              ),
      ),
      builder: (_, child) {
        // He can't keep still either: the faster it goes, the more he is shaken.
        final shake = min(motion.speed.abs() / 9, 1.0) * 5, t = motion.clock;
        return Transform.translate(offset: Offset(shake * sin(t * 71), 3 * sin(t * 2.4) + shake * cos(t * 83)), child: child);
      },
    ),
  );
}
