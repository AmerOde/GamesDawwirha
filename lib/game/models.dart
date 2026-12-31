import 'package:flutter/material.dart';

import '../widgets/portrait_frame.dart';

import '../content/packs.dart';
import '../content/question_bank.dart';
import '../core/numbers.dart';
import '../core/remote.dart';
import '../core/theme.dart';

/// The painted player portraits, one per file in assets/images/avatars/: a man
/// and a woman in turn.
final playerAvatars = [for (var i = 1; i <= 12; i++) 'assets/images/avatars/avatar_${i.toString().padLeft(2, '0')}.webp'];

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

/// Someone in the majlis. Scores live in the game state, not here, so the
/// same roster can be reused for a new سهرة.
@immutable
class Player {
  const Player({required this.id, required this.name, required this.emoji, required this.color, this.avatar});

  final int id;
  final String name;
  final String emoji;
  final Color color;

  /// A painted portrait, with the frame it is in (see [PortraitFrame]). Null
  /// means the player shows their emoji. The emoji is kept either way, for
  /// inline text such as "😎 سعود".
  final String? avatar;

  /// The portrait alone.
  String? get portrait => avatar == null ? null : PortraitFrame.split(avatar!).$1;

  Player copyWith({String? name, String? emoji, Color? color, String? avatar, bool clearAvatar = false}) =>
      Player(id: id, name: name ?? this.name, emoji: emoji ?? this.emoji, color: color ?? this.color, avatar: clearAvatar ? null : avatar ?? this.avatar);

  @override
  bool operator ==(Object other) => other is Player && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

enum GameMode { solo, teams }

enum GameLength {
  short(Dial.shortRounds, 'قصيرة'),
  normal(Dial.normalRounds, 'عادية'),
  long(Dial.longRounds, 'طويلة');

  const GameLength(this.rounds, this.label);

  /// How many rounds it has: `remote[length.rounds]`.
  final Dial rounds;
  final String label;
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

/// The game's segments (GAME_DESIGN.md §4). [plannable] rounds fill the
/// round plan; the wheel is an interlude between them, never a round.
/// [perTurn] rounds hand the phone to each player in turn; the others are
/// played by the whole group around one phone.
enum RoundType implements Switchable {
  whoAmongUs('مين فينا؟', '🤭', deals: ContentKind.who, minPlayers: PartyNumbers.whoMinPlayers),
  actIt('مثّلها', '🎭', deals: ContentKind.act, perTurn: true, minPlayers: PartyNumbers.actMinPlayers),
  proverb('كمّل المثل', '📜', deals: ContentKind.proverbs),
  trivia('تحدي المعلومات', '🧠', deals: ContentKind.trivia, perTurn: true),
  fingers('حطّ إصبعك', '✋', minPlayers: PartyNumbers.fingersMinPlayers),
  dialect('تحدي اللهجات', '🗣️', deals: ContentKind.dialects, perTurn: true),
  wheel('عجلة الحكم', '🎡', deals: ContentKind.dares, plannable: false, minPlayers: PartyNumbers.wheelMinPlayers);

  const RoundType(this.label, this.emoji, {this.deals, this.perTurn = false, this.plannable = true, this.minPlayers = PartyNumbers.minPlayers});
  final String label;
  final String emoji;

  /// What it needs from the question bank; null for nothing.
  final ContentKind? deals;
  final bool perTurn;
  final bool plannable;

  /// The fewest players this round makes sense with.
  final int minPlayers;

  String get title => '$emoji $label';

  @override
  String get switchName => 'round_$name';
}

@immutable
class GameSettings {
  const GameSettings({
    this.mode = GameMode.solo,
    this.length = GameLength.normal,
    this.pack = ContentPack.baseId,
    this.rounds = allRounds,
    this.wheel = true,
    this.bets = true,
    this.duels = true,
  });

  /// Every round type the players can pick.
  static const allRounds = {RoundType.whoAmongUs, RoundType.actIt, RoundType.proverb, RoundType.trivia, RoundType.fingers, RoundType.dialect};

  final GameMode mode;
  final GameLength length;

  /// The id of the chosen pack. It is kept even while that pack is not to be
  /// had: see [packToPlay].
  final String pack;

  /// The round types this سهرة plays (never empty).
  final Set<RoundType> rounds;

  /// Whether عجلة الحكم comes up between rounds.
  final bool wheel;

  /// 💰 Secret bets on who wins the last round.
  final bool bets;

  /// ⚔️ الثأر: a head-to-head question between two close players.
  final bool duels;

  GameSettings copyWith({GameMode? mode, GameLength? length, String? pack, Set<RoundType>? rounds, bool? wheel, bool? bets, bool? duels}) => GameSettings(
    mode: mode ?? this.mode,
    length: length ?? this.length,
    pack: pack ?? this.pack,
    rounds: rounds ?? this.rounds,
    wheel: wheel ?? this.wheel,
    bets: bets ?? this.bets,
    duels: duels ?? this.duels,
  );

  /// The round types that work with [players] players. ✋ needs a finger from
  /// everyone on one screen, which may follow only so many [touches]. One that
  /// [remote] switched off is out, unless that would leave nothing to play. And
  /// a [pack] brings its own: what it has nothing of is left out, as long as
  /// enough others are there.
  static Set<RoundType> roundsFor(int players, {int? touches, Remote remote = const Remote(), ContentPack? pack}) {
    final can = {
      for (final t in allRounds)
        if (t.minPlayers <= players && (t != RoundType.fingers || touches == null || players <= touches)) t,
    };
    final on = can.where(remote.isOn).toSet(), able = on.isEmpty ? can : on;
    if (pack == null) return able;
    final own = able.where((t) => t.deals == null || pack.has.contains(t.deals!.file)).toSet();
    return own.length < PartyNumbers.leastKinds ? able : own;
  }

  /// These settings with whatever [players] can't play now, or what is not in
  /// the [theme] they picked, switched off. The stored settings keep the group's
  /// choices for when more people join, or for another pack.
  GameSettings fitTo(int players, {int? touches, Remote remote = const Remote(), ContentPack? theme}) {
    final ok = roundsFor(players, touches: touches, remote: remote, pack: theme);
    final picked = rounds.intersection(ok);
    final group = players >= PartyNumbers.groupMinPlayers;
    return copyWith(
      rounds: picked.isEmpty ? ok : picked,
      mode: group ? mode : GameMode.solo,
      wheel: wheel && players >= RoundType.wheel.minPlayers && remote.isOn(RoundType.wheel),
      duels: duels && group && remote.isOn(Part.duels),
      bets: bets && group && remote.isOn(Part.bets),
    );
  }

  /// The group picked these of the [offered] rounds. What was not offered (too
  /// few players for it, or switched off for now) stays as they had it.
  GameSettings pick(Set<RoundType> picked, {required Set<RoundType> offered}) => copyWith(rounds: {...rounds.difference(offered), ...picked});

  /// Turns [t] on or off, keeping at least one round type.
  GameSettings toggleRound(RoundType t) {
    if (!rounds.contains(t)) return copyWith(rounds: {...rounds, t});
    if (rounds.length == 1) return this;
    return copyWith(rounds: {...rounds}..remove(t));
  }
}

/// What each player did during the game. Feeds the funny titles on the
/// result card later (GAME_DESIGN.md §6).
@immutable
class PlayerStats {
  const PlayerStats({
    this.score = 0,
    this.answered = 0,
    this.correct = 0,
    this.answerMillis = 0,
    this.votesReceived = 0,
    this.majorityVotes = 0,
    this.wordsGuessed = 0,
    this.proverbsWon = 0,
    this.daresDone = 0,
    this.daresSkipped = 0,
    this.fingersWon = 0,
    this.duelsWon = 0,
    this.betsWon = 0,
  });

  final int score;

  /// Trivia questions answered, and how many were right.
  final int answered;
  final int correct;

  /// Total time spent before answering, for "the slowest" title.
  final int answerMillis;

  /// مين فينا: votes this player got ("most exposed"), and how often they
  /// voted with the majority ("knows the group").
  final int votesReceived;
  final int majorityVotes;

  /// مثّلها words guessed while holding the phone.
  final int wordsGuessed;
  final int proverbsWon;
  final int daresDone;
  final int daresSkipped;

  /// ✋ challenges, ⚔️ duels and 💰 bets won.
  final int fingersWon;
  final int duelsWon;
  final int betsWon;

  PlayerStats add({required int points, required bool correct, required int millis}) =>
      copyWith(score: score + points, answered: answered + 1, correct: this.correct + (correct ? 1 : 0), answerMillis: answerMillis + millis);

  PlayerStats copyWith({
    int? score,
    int? answered,
    int? correct,
    int? answerMillis,
    int? votesReceived,
    int? majorityVotes,
    int? wordsGuessed,
    int? proverbsWon,
    int? daresDone,
    int? daresSkipped,
    int? fingersWon,
    int? duelsWon,
    int? betsWon,
  }) => PlayerStats(
    score: score ?? this.score,
    answered: answered ?? this.answered,
    correct: correct ?? this.correct,
    answerMillis: answerMillis ?? this.answerMillis,
    votesReceived: votesReceived ?? this.votesReceived,
    majorityVotes: majorityVotes ?? this.majorityVotes,
    wordsGuessed: wordsGuessed ?? this.wordsGuessed,
    proverbsWon: proverbsWon ?? this.proverbsWon,
    daresDone: daresDone ?? this.daresDone,
    daresSkipped: daresSkipped ?? this.daresSkipped,
    fingersWon: fingersWon ?? this.fingersWon,
    duelsWon: duelsWon ?? this.duelsWon,
    betsWon: betsWon ?? this.betsWon,
  );
}

/// One ✋ challenge: everyone's finger on the screen at once.
enum FingerGame {
  reaction('⚡', 'أسرع واحد', 'لا تشيلون لين الشاشة تصير خضرا… بعدها أسرع واحد يشيل يفوز', PartyNumbers.fingerReactionPoints),
  bomb('💣', 'القنبلة', 'شيلوا قبل لا تنفجر! آخر واحد يشيل قبل الانفجار يفوز', PartyNumbers.fingerBombPoints),
  luck('🍀', 'إصبع الحظ', 'خلّوا أصابعكم… والحظ يختار واحد منكم', PartyNumbers.fingerLuckPoints);

  const FingerGame(this.emoji, this.label, this.rule, this.points);
  final String emoji;
  final String label;
  final String rule;

  /// Before the last round's multiplier.
  final int points;
}

/// A secret 💰 bet on who wins the last round: a player in solo mode, a
/// team in team mode. A player with no points yet gets a free bet that can
/// only win.
@immutable
class Bet {
  const Bet({required this.amount, this.player, this.team, this.free = false});
  final int amount;
  final int? player;
  final Team? team;
  final bool free;
}

/// A مثّلها twist: a rule for the whole turn that makes acting harder, and
/// every word guessed under it worth more ([PartyNumbers.twistPoints]).
enum ActTwist {
  silent('🤐', 'بدون ولا صوت', 'تمثيل بالحركات بس، ممنوع أي صوت'),
  talkOnly('🗣️', 'كلام بس', 'الأيادي ورا الظهر، وصف بالكلام بس'),
  soundsOnly('👂', 'أصوات بس', 'لا كلام ولا حركات: أصوات وبس'),
  oneHand('✋', 'بإيد وحدة', 'تمثيل بإيد وحدة، الثانية بالجيب'),
  slowMo('🐢', 'بالحركة البطيئة', 'كل التمثيل بالسلو موشن'),
  oneWord('☝️', 'كلمة وحدة', 'كل واحد يقول كلمة وحدة بس كتلميح');

  const ActTwist(this.emoji, this.label, this.rule);
  final String emoji;
  final String label;
  final String rule;
}
