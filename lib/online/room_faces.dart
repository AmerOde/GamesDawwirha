import 'dart:math';

import 'package:flutter/material.dart';

import '../game/models.dart';
import '../game/names.dart';
import '../widgets/medal.dart';
import '../widgets/player_avatar.dart';
import '../widgets/slab.dart';
import 'room_state.dart';

/// The painted portraits in a room. What goes from phone to phone is one emoji
/// per player: each portrait has one of its own that stands for it. A phone
/// that doesn't know that yet shows the emoji, which is a bit like it.
abstract final class RoomFaces {
  static const _signs = ['👳🏻', '🧕🏻', '👳🏼', '🧕🏼', '🧢', '👩🏻', '🧔🏻', '🧕🏽', '👨🏻', '🧕🏾', '👦🏻', '👒'];

  /// All there is to pick from, the portraits first.
  static const all = [..._signs, ...playerEmojis];

  /// A portrait for somebody called [name] who hasn't picked one yet. Friends
  /// who all leave it at that still don't look alike.
  static String any([String name = '']) {
    final fitting = _signs.where((sign) => fits(sign, name)).toList();
    return fitting[Random().nextInt(fitting.length)];
  }

  /// Whether [sign] goes with somebody called [name]. An emoji always does.
  static bool fits(String sign, String name) {
    final face = Face.of(name), art = portrait(sign);
    return face == null || art == null || Face.on(art) == face;
  }

  /// The portrait that [sign] stands for; null when it is just an emoji.
  static String? portrait(String sign) => switch (_signs.indexOf(sign)) {
    -1 => null,
    final i => playerAvatars[i],
  };

  /// What stands for the portrait [art].
  static String? signOf(String? art) => switch (art == null ? -1 : playerAvatars.indexOf(art)) {
    -1 => null,
    final i => _signs[i],
  };
}

extension RoomLook on RoomPlayer {
  Color get tint => playerColors[color % playerColors.length];
  String? get avatar => RoomFaces.portrait(emoji);
}

/// A room player as a game [Player], for the shared player widgets.
Player asPlayer(RoomPlayer p, int i) => Player(id: i, name: p.name, emoji: p.emoji, color: p.tint, avatar: p.avatar);

/// Someone in the room. Whoever is [away] sleeps.
class RoomAvatar extends StatelessWidget {
  const RoomAvatar(this.player, {super.key, this.size = 40, this.ring, this.away = false});
  final RoomPlayer player;
  final double size;
  final Color? ring;
  final bool away;

  @override
  Widget build(BuildContext context) => away
      ? PlayerAvatar(emoji: '💤', color: const Color(0xFF6B5C94), size: size, ring: ring)
      : PlayerAvatar(emoji: player.emoji, avatar: player.avatar, color: player.tint, size: size, ring: ring);
}

/// A few of them, one next to the other, and how many more there are.
class RoomFacesRow extends StatelessWidget {
  const RoomFacesRow(this.players, {super.key, this.size = 28, this.most = 5});
  final List<RoomPlayer> players;
  final double size;

  /// Of more than this only a number is left.
  final int most;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      height: size,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, p) in players.take(most).indexed)
            Align(
              widthFactor: i == 0 ? 1 : .74,
              child: RoomAvatar(p, size: size),
            ),
          if (players.length > most)
            Align(
              widthFactor: .9,
              child: Medal.text('+${players.length - most}', size: size, look: SlabLook.violet),
            ),
        ],
      ),
    ),
  );
}
