import 'package:flutter/material.dart';

import '../core/sfx.dart';
import '../core/theme.dart';
import 'game_icon.dart';
import 'lit_picture.dart';

/// A setting with a picture, a line of explanation and a switch. Without
/// [onChanged] it is faded and cannot be switched.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, this.emoji = '', this.picture, required this.title, required this.sub, required this.value, required this.onChanged});
  final String emoji;

  /// In place of the emoji: three wide to two high, and lit while the switch
  /// is on.
  final Widget? picture;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return MergeSemantics(
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: change == null ? .45 : 1,
        child: _Row(
          start: switch (picture) {
            null => GameIcon(emoji: emoji, size: 28),
            final p => ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 84,
                height: 56,
                child: LitPicture(on: value, child: p),
              ),
            ),
          },
          title: title,
          sub: sub,
          end: Switch(
            value: value,
            activeThumbColor: AppColors.cream,
            activeTrackColor: AppColors.turquoise,
            onChanged: change == null
                ? null
                : (v) {
                    Sfx.instance
                      ..play(Sound.pop)
                      ..tap();
                    change(v);
                  },
          ),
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
          start: GameIcon(emoji: emoji, size: 28),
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
  const _Row({required this.start, required this.title, required this.sub, required this.end});
  final Widget start;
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
          start,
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
