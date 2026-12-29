import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'cover_picture.dart';
import 'gold_frame.dart';
import 'juice.dart';
import 'lit_picture.dart';
import 'medal.dart';
import 'slab.dart';

/// A round by its big picture, in a golden frame: lit when it is in. It takes
/// all of the room there is, three wide to two high.
class CoverTile extends StatelessWidget {
  const CoverTile({super.key, required this.label, this.cover, this.art, required this.emoji, required this.on, required this.onTap});
  final String label;

  /// The picture, as [CoverPicture] takes it.
  final String? cover, art;
  final String emoji;
  final bool on;
  final VoidCallback onTap;

  static const _edge = 6.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final small = box.maxWidth < 140;
      return Semantics(
        button: true,
        selected: on,
        child: PressScale(
          onTap: () {
            Sfx.instance.play(Sound.pop);
            onTap();
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              LitPicture(
                on: on,
                child: GoldFrame(
                  wide: small ? 5 : _edge,
                  radius: small ? 16 : 20,
                  child: DecoratedBox(
                    position: DecorationPosition.foreground,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x000F0B26), Color(0x000F0B26), Color(0xF20F0B26)],
                        stops: [0, .48, .94],
                      ),
                    ),
                    child: CoverPicture(cover, emoji: emoji, art: art),
                  ),
                ),
              ),
              Positioned(
                left: small ? 8 : 12,
                right: small ? 8 : 12,
                bottom: _edge + GoldFrame.depth + (small ? -1 : 1),
                height: small ? 24 : 32,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: AppText.big.copyWith(
                      fontSize: small ? 18 : 24,
                      height: 1.3,
                      color: on ? Colors.white : AppColors.cream.withValues(alpha: .62),
                      shadows: const [
                        Shadow(color: Slab.ink, offset: Offset(0, 2)),
                        Shadow(color: Slab.ink, offset: Offset(0, 3)),
                      ],
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: small ? 0 : 3,
                end: small ? 0 : 3,
                child: _Check(on: on, size: small ? 25 : 32),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// In or out, in the corner of its picture.
class _Check extends StatelessWidget {
  const _Check({required this.on, required this.size});
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Medal(size: size, look: SlabLook.off),
      AnimatedScale(
        scale: on ? 1 : 0,
        duration: const Duration(milliseconds: 320),
        curve: on ? Curves.easeOutBack : Curves.easeIn,
        child: Medal.icon(Icons.check_rounded, size: size, look: SlabLook.right),
      ),
    ],
  );
}
