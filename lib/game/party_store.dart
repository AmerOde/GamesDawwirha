import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/numbers.dart';
import '../core/save_slot.dart';
import '../core/telemetry.dart';
import 'models.dart';

/// The group from the last سهرة and how they like to play, so nobody types
/// ten names twice. Stays on this phone.
@immutable
class Party {
  const Party({this.players = const [], this.settings = const GameSettings()});

  /// Reads what it can: a portrait, a round or a pack that this version does
  /// not have falls back to the usual, and the rest is kept.
  factory Party.fromJson(Map<String, dynamic> j) {
    final players = <Player>[];
    for (final p in (j['players'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final name = p['name'] as String;
      final emoji = p['emoji'] as String;
      final avatar = p['avatar'] as String?;
      if (players.length == PartyNumbers.maxPlayers || name.trim().isEmpty || players.any((x) => x.name == name)) continue;
      players.add(
        Player(
          id: players.length + 1,
          name: name,
          emoji: playerEmojis.contains(emoji) ? emoji : playerEmojis[players.length % playerEmojis.length],
          color: playerColors[(p['color'] as int) % playerColors.length],
          avatar: playerAvatars.contains(avatar) ? avatar : null,
        ),
      );
    }
    final s = (j['settings'] as Map<String, dynamic>?) ?? const {};
    const usual = GameSettings();
    final off = {...(s['off'] as List? ?? const [])};
    final rounds = {
      for (final t in GameSettings.allRounds)
        if (!off.contains(t.name)) t,
    };
    final pack = ContentPack.values.asNameMap()[s['pack']] ?? usual.pack;
    return Party(
      players: players,
      settings: GameSettings(
        mode: GameMode.values.asNameMap()[s['mode']] ?? usual.mode,
        length: GameLength.values.asNameMap()[s['length']] ?? usual.length,
        pack: pack.available ? pack : usual.pack,
        familyMode: s['family'] as bool? ?? usual.familyMode,
        rounds: rounds.isEmpty ? usual.rounds : rounds,
        wheel: s['wheel'] as bool? ?? usual.wheel,
        bets: s['bets'] as bool? ?? usual.bets,
        duels: s['duels'] as bool? ?? usual.duels,
      ),
    );
  }

  final List<Player> players;
  final GameSettings settings;

  Map<String, dynamic> toJson() => {
    'players': [
      for (final p in players)
        {'name': p.name, 'emoji': p.emoji, 'color': playerColors.indexOf(p.color).clamp(0, playerColors.length - 1), if (p.avatar != null) 'avatar': p.avatar},
    ],
    'settings': {
      'mode': settings.mode.name,
      'length': settings.length.name,
      'pack': settings.pack.name,
      'family': settings.familyMode,
      // What was switched off, so a round added in an update starts on.
      'off': [
        for (final t in GameSettings.allRounds)
          if (!settings.rounds.contains(t)) t.name,
      ],
      'wheel': settings.wheel,
      'bets': settings.bets,
      'duels': settings.duels,
    },
  };
}

/// Keeps the [Party] on the phone.
class PartyStore {
  PartyStore(SharedPreferences? prefs) : _slot = SaveSlot(prefs, 'party_v1', parse: Party.fromJson, toJson: (p) => p.toJson());

  /// Nothing is written anywhere: for tests, or when storage is unavailable.
  PartyStore.memory() : this(null);

  static Future<PartyStore> load() async {
    try {
      return PartyStore(await SharedPreferences.getInstance());
    } catch (e, st) {
      Telemetry.error(e, st, where: 'party store');
      return PartyStore.memory();
    }
  }

  final SaveSlot<Party> _slot;
  late Party _party = _slot.read() ?? const Party();

  Party get party => _party;

  void keep({List<Player>? players, GameSettings? settings}) {
    _party = Party(players: players ?? _party.players, settings: settings ?? _party.settings);
    _slot.write(_party);
  }
}

/// The saved group; main() loads it before the first screen.
final partyStoreProvider = Provider<PartyStore>((ref) => PartyStore.memory());
