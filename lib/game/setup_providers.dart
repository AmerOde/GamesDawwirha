import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/numbers.dart';
import '../widgets/portrait_frame.dart';
import 'game_controller.dart';
import 'models.dart';
import 'names.dart';
import 'party_store.dart';

/// The players around the phone, remembered from one سهرة to the next.
class RosterController extends Notifier<List<Player>> {
  int _nextId = 1;

  /// Screenshot and marketing builds only (`--dart-define=DEMO_ROSTER=true`):
  /// start with a ready group, since the emulator can't type Arabic names.
  static const _demo = bool.fromEnvironment('DEMO_ROSTER');

  @override
  List<Player> build() {
    if (!_demo) {
      final store = ref.watch(partyStoreProvider);
      listenSelf((before, now) {
        if (before != null) store.keep(players: now);
      });
      final saved = store.party.players;
      _nextId = saved.length + 1;
      return saved;
    }
    const names = ['فهد', 'ناصر', 'تركي', 'سعد'];
    const portraits = [11, 9, 7, 5];
    return [
      for (var i = 0; i < names.length; i++)
        Player(id: _nextId++, name: names[i], emoji: playerEmojis[i], color: playerColors[i], avatar: playerAvatars[portraits[i] - 1]),
    ];
  }

  bool get isFull => state.length >= PartyNumbers.maxPlayers;

  /// The look that the next player gets unless they pick one. Their portrait
  /// goes with their [name]; when none of those is left, they get an emoji.
  ({String emoji, String? avatar, Color color}) lookFor(String name) {
    final usedEmoji = state.map((p) => p.emoji).toSet();
    final usedColor = state.map((p) => p.color).toSet();
    final face = Face.of(name);
    return (
      emoji: playerEmojis.firstWhere((e) => !usedEmoji.contains(e), orElse: () => playerEmojis.first),
      avatar: _freePortraits.where((a) => face == null || Face.on(a) == face).firstOrNull,
      color: playerColors.firstWhere((c) => !usedColor.contains(c), orElse: () => playerColors.first),
    );
  }

  Iterable<String> get _freePortraits => playerAvatars.where((a) => state.every((p) => p.portrait != a));

  /// The portraits that the next player may start with, whatever their name.
  Set<String> get nextPortraits => {for (final face in Face.values) ..._freePortraits.where((a) => Face.on(a) == face).take(1)};

  /// Adds a player with the picked look, or with [lookFor] them. A picked
  /// [emoji] means no portrait. Returns an error message for the UI, or
  /// null when added.
  String? add(String rawName, {String? avatar, String? emoji}) {
    final name = rawName.trim();
    if (name.isEmpty) return 'اكتب الاسم أول';
    if (name.length > NameNumbers.player) return 'الاسم طويل شوي، اختصره';
    if (isFull) return 'الحد ${PartyNumbers.maxPlayers} لاعبين';
    if (state.any((p) => p.name == name)) return 'الاسم موجود، ميّزه بحرف';
    final look = lookFor(name);
    final portrait = avatar == null ? null : PortraitFrame.split(avatar).$1;
    final taken = state.any((p) => (portrait != null && p.portrait == portrait) || (emoji != null && p.emoji == emoji));
    state = [
      ...state,
      Player(
        id: _nextId++,
        name: name,
        emoji: !taken && emoji != null ? emoji : look.emoji,
        color: look.color,
        avatar: taken ? look.avatar : (emoji != null ? null : avatar ?? look.avatar),
      ),
    ];
    return null;
  }

  void remove(Player p) => state = state.where((x) => x != p).toList();

  void clear() => state = const [];

  /// Undoes [clear].
  void bringBack(List<Player> group) => state = group;

  /// Picking an emoji drops the portrait, so the emoji shows.
  void setEmoji(Player p, String emoji) => state = [for (final x in state) x == p ? x.copyWith(emoji: emoji, clearAvatar: true) : x];

  void setAvatar(Player p, String avatar) => state = [for (final x in state) x == p ? x.copyWith(avatar: avatar) : x];
}

final rosterProvider = NotifierProvider<RosterController, List<Player>>(RosterController.new);

class SettingsController extends Notifier<GameSettings> {
  @override
  GameSettings build() {
    final store = ref.watch(partyStoreProvider);
    listenSelf((before, now) {
      if (before != null) store.keep(settings: now);
    });
    return store.party.settings;
  }

  void update(GameSettings Function(GameSettings) f) => state = f(state);
}

final settingsProvider = NotifierProvider<SettingsController, GameSettings>(SettingsController.new);

/// Team split for team mode. Re-split automatically when the roster changes;
/// the players can then move people between teams by tapping.
class TeamsController extends Notifier<Map<int, Team>> {
  final _rnd = Random();

  @override
  Map<int, Team> build() {
    final roster = ref.watch(rosterProvider);
    return GameController.splitTeams(roster, _rnd);
  }

  void shuffle() => state = GameController.splitTeams(ref.read(rosterProvider), _rnd);

  void toggle(Player p) => state = {...state, p.id: (state[p.id] ?? Team.coffee).other};
}

final teamsProvider = NotifierProvider<TeamsController, Map<int, Team>>(TeamsController.new);
