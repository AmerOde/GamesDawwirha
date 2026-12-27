import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'game_icon.dart';

/// A setting with a picture, a line of explanation and a switch.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.emoji, this.art, required this.title, required this.sub, required this.value, required this.onChanged});
  final String emoji;
  final String? art;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: _Row(
        emoji: emoji,
        art: art,
        title: title,
        sub: sub,
        end: Switch(
          value: value,
          activeThumbColor: AppColors.cream,
          activeTrackColor: AppColors.turquoise,
          onChanged: (v) {
            Sfx.instance
              ..play(Sound.pop)
              ..tap();
            onChanged(v);
          },
        ),
      ),
    );
  }
}

/// The same, for something that opens.
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.emoji, required this.title, required this.sub, required this.onTap, this.icon = Icons.arrow_forward_ios_rounded});
  final String emoji;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Sfx.instance
            ..play(Sound.pop)
            ..tap();
          onTap();
        },
        child: _Row(
          emoji: emoji,
          title: title,
          sub: sub,
          end: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, size: 20, color: AppColors.turquoise),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.emoji, this.art, required this.title, required this.sub, required this.end});
  final String emoji;
  final String? art;
  final String title;
  final String sub;
  final Widget end;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: Row(
        children: [
          GameIcon(emoji: emoji, asset: art, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.button.copyWith(fontSize: 19, color: AppColors.cream)),
                Text(sub, style: AppText.small),
              ],
            ),
          ),
          end,
        ],
      ),
    );
  }
}
