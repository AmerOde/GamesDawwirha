import 'package:flutter/material.dart';

import '../../game/models.dart';
import '../../widgets/cover_tile.dart';
import '../rounds/registry.dart';

/// The rounds this group can play, by their pictures: lit when they are in.
class RoundTiles extends StatelessWidget {
  const RoundTiles({super.key, required this.types, required this.selected, required this.onTap});
  final Set<RoundType> types;
  final Set<RoundType> selected;
  final ValueChanged<RoundType> onTap;

  static const _gap = 9.0;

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
              child: CoverTile(label: t.label, cover: t.spec.cover, art: t.spec.art, emoji: t.emoji, on: selected.contains(t), onTap: () => onTap(t)),
            ),
        ],
      );
    },
  );
}
