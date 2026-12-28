import 'package:flutter/material.dart';

import '../../core/sfx.dart';
import '../../core/theme.dart';
import '../../game/models.dart';
import '../../widgets/cover_picture.dart';
import '../../widgets/juice.dart';
import '../../widgets/lit_picture.dart';
import '../rounds/registry.dart';

/// The rounds this group can play, by their pictures: lit when they are in.
class RoundTiles extends StatelessWidget {
  const RoundTiles({super.key, required this.types, required this.selected, required this.onTap});
  final Set<RoundType> types;
  final Set<RoundType> selected;
  final ValueChanged<RoundType> onTap;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final across = (room.maxWidth / 190).floor().clamp(2, 6), wide = (room.maxWidth - _gap * (across - 1)) / across;
      return Wrap(
        // One that is left over lies in the middle.
        alignment: WrapAlignment.center,
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final t in types)
            SizedBox(
              width: wide,
              height: wide / 1.5,
              child: _Tile(type: t, on: selected.contains(t), onTap: () => onTap(t)),
            ),
        ],
      );
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.type, required this.on, required this.onTap});
  final RoundType type;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: PressScale(
      onTap: () {
        Sfx.instance.play(Sound.pop);
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        // The rim is drawn over the picture, so it never moves it.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? AppColors.turquoise : Colors.white24, width: on ? 3.5 : 2),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: on ? [BoxShadow(color: AppColors.turquoise.withValues(alpha: .35), blurRadius: 14)] : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              LitPicture(
                on: on,
                child: CoverPicture(type.spec.cover, emoji: type.emoji, art: type.spec.art),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000F0B26), Color(0x000F0B26), Color(0xF20F0B26)],
                    stops: [0, .46, .92],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 5,
                height: 34,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    type.label,
                    style: AppText.button.copyWith(
                      fontSize: 21,
                      color: on ? Colors.white : AppColors.cream.withValues(alpha: .62),
                      shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                ),
              ),
              PositionedDirectional(top: 7, end: 7, child: _Check(on: on)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// In or out, in the corner of its picture.
class _Check extends StatelessWidget {
  const _Check({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0x990F0B26),
      border: Border.all(color: on ? Colors.white : Colors.white54, width: 2),
    ),
    child: AnimatedScale(
      scale: on ? 1 : 0,
      duration: const Duration(milliseconds: 320),
      curve: on ? Curves.easeOutBack : Curves.easeIn,
      child: const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFF12A594)),
        child: Icon(Icons.check_rounded, size: 21, color: Colors.white),
      ),
    ),
  );
}
