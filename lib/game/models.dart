import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Emojis a player can pick to stand out on the shared phone.
const playerEmojis = ['😎', '🌸', '🦅', '🐪', '☕', '⚽', '🌙', '🔥', '👑', '🐎', '🦁', '🌴', '🎯', '🍉', '🎮', '⭐'];

/// Player colors: distinct enough to tell apart at a glance on a dark night sky.
const playerColors = [
  AppColors.orange,
  AppColors.turquoise,
  AppColors.gold,
  AppColors.coral,
  Color(0xFF8C7CFF),
  Color(0xFF5CC8FF),
  Color(0xFF9BE15D),
  Color(0xFFFF8FD1),
  Color(0xFFF6DDB0),
  Color(0xFFB98CFF),
];

const minPlayers = 3;
const maxPlayers = 10;

/// Someone in the majlis. Scores live in the game state, not here, so the
/// same roster can be reused for a new سهرة.
@immutable
class Player {
  const Player({required this.id, required this.name, required this.emoji, required this.color});

  final int id;
  final String name;
  final String emoji;
  final Color color;

  Player copyWith({String? name, String? emoji, Color? color}) =>
      Player(id: id, name: name ?? this.name, emoji: emoji ?? this.emoji, color: color ?? this.color);

  @override
  bool operator ==(Object other) => other is Player && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum GameMode { solo, teams }

enum GameLength {
  short(3, 'قصيرة'),
  normal(5, 'عادية'),
  long(8, 'طويلة');

  const GameLength(this.rounds, this.label);
  final int rounds;
  final String label;
}

/// A content pack. Only the base pack ships in v1 of the structure; the paid
/// packs are listed so the setup screen can show them as "coming soon".
enum ContentPack {
  base('الأساسية', '🎉', available: true),
  ramadan('رمضان', '🌙'),
  family('العيلة', '👨‍👩‍👧'),
  youth('الشباب', '🔥'),
  football('الكورة', '⚽'),
  jordan('الأردن', '🇯🇴');

  const ContentPack(this.label, this.emoji, {this.available = false});
  final String label;
  final String emoji;
  final bool available;
}

/// The two teams in team mode, with Gulf-flavored names.
enum Team {
  coffee('فريق القهوة', '☕', AppColors.orange),
  tea('فريق الشاي', '🍵', AppColors.turquoise);

  const Team(this.label, this.emoji, this.color);
  final String label;
  final String emoji;
  final Color color;

  Team get other => this == coffee ? tea : coffee;
}

/// The game's segments (GAME_DESIGN.md §4). [implemented] gates which ones
/// the round planner may pick while the rest are being built.
enum RoundType {
  whoAmongUs('مين فينا؟', '🫵'),
  actIt('مثّلها', '🎭'),
  proverb('كمّل المثل', '📜'),
  trivia('تحدي المعلومات', '🧠', implemented: true),
  wheel('عجلة الحكم', '🎲');

  const RoundType(this.label, this.emoji, {this.implemented = false});
  final String label;
  final String emoji;
  final bool implemented;

  String get title => '$emoji $label';
}

@immutable
class GameSettings {
  const GameSettings({this.mode = GameMode.solo, this.length = GameLength.normal, this.pack = ContentPack.base, this.familyMode = false});

  final GameMode mode;
  final GameLength length;
  final ContentPack pack;
  final bool familyMode;

  GameSettings copyWith({GameMode? mode, GameLength? length, ContentPack? pack, bool? familyMode}) => GameSettings(
    mode: mode ?? this.mode,
    length: length ?? this.length,
    pack: pack ?? this.pack,
    familyMode: familyMode ?? this.familyMode,
  );
}

/// What each player did during the game. Feeds the funny titles on the
/// result card later (GAME_DESIGN.md §6).
@immutable
class PlayerStats {
  const PlayerStats({this.score = 0, this.answered = 0, this.correct = 0, this.answerMillis = 0});

  final int score;
  final int answered;
  final int correct;

  /// Total time spent before answering, for "the slowest" title.
  final int answerMillis;

  PlayerStats add({required int points, required bool correct, required int millis}) => PlayerStats(
    score: score + points,
    answered: answered + 1,
    correct: this.correct + (correct ? 1 : 0),
    answerMillis: answerMillis + millis,
  );
}
