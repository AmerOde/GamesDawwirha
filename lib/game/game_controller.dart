import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/question_bank.dart';
import 'models.dart';

/// Where the سهرة is right now. The game screen shows one view per phase.
enum GamePhase { roundIntro, passPhone, turn, roundScores, finished }

/// A row on a scoreboard: a player in solo mode, a team in team mode.
@immutable
class Standing {
  const Standing({required this.label, required this.emoji, required this.color, required this.score, required this.players});
  final String label;
  final String emoji;
  final Color color;
  final int score;
  final List<Player> players;
}

@immutable
class GameState {
  const GameState({
    required this.settings,
    required this.roster,
    required this.teams,
    required this.stats,
    required this.plan,
    required this.roundIndex,
    required this.turnOrder,
    required this.turnIndex,
    required this.phase,
    this.trivia,
  });

  final GameSettings settings;
  final List<Player> roster;

  /// Team of each player id (empty in solo mode).
  final Map<int, Team> teams;
  final Map<int, PlayerStats> stats;

  /// The round type of every round, decided at the start.
  final List<RoundType> plan;
  final int roundIndex;
  final List<Player> turnOrder;
  final int turnIndex;
  final GamePhase phase;

  /// The question for the current trivia turn.
  final TriviaItem? trivia;

  bool get isTeams => settings.mode == GameMode.teams;
  RoundType get round => plan[roundIndex];
  int get roundCount => plan.length;
  bool get isLastRound => roundIndex == plan.length - 1;
  bool get isLastTurn => turnIndex == turnOrder.length - 1;
  Player get currentPlayer => turnOrder[turnIndex];
  Team? teamOf(Player p) => teams[p.id];
  int scoreOf(Player p) => stats[p.id]?.score ?? 0;

  /// Sorted best first. Teams sum their members' points.
  List<Standing> get standings {
    final List<Standing> rows;
    if (isTeams) {
      rows = [
        for (final t in Team.values)
          Standing(
            label: t.label,
            emoji: t.emoji,
            color: t.color,
            players: roster.where((p) => teams[p.id] == t).toList(),
            score: roster.where((p) => teams[p.id] == t).fold(0, (s, p) => s + scoreOf(p)),
          ),
      ];
    } else {
      rows = [
        for (final p in roster) Standing(label: p.name, emoji: p.emoji, color: p.color, score: scoreOf(p), players: [p]),
      ];
    }
    return rows..sort((a, b) => b.score.compareTo(a.score));
  }

  GameState copyWith({
    Map<int, PlayerStats>? stats,
    int? roundIndex,
    List<Player>? turnOrder,
    int? turnIndex,
    GamePhase? phase,
    TriviaItem? trivia,
  }) => GameState(
    settings: settings,
    roster: roster,
    teams: teams,
    stats: stats ?? this.stats,
    plan: plan,
    roundIndex: roundIndex ?? this.roundIndex,
    turnOrder: turnOrder ?? this.turnOrder,
    turnIndex: turnIndex ?? this.turnIndex,
    phase: phase ?? this.phase,
    trivia: trivia ?? this.trivia,
  );
}

/// The round engine: plans rounds, orders turns, keeps score.
class GameController extends Notifier<GameState?> {
  GameController({Random? random}) : _rnd = random ?? Random();

  final Random _rnd;
  QuestionDeck<TriviaItem>? _triviaDeck;

  @override
  GameState? build() => null;

  void start({required List<Player> roster, required GameSettings settings, required Map<int, Team> teams, required QuestionBank bank}) {
    assert(roster.length >= minPlayers && roster.length <= maxPlayers);
    _triviaDeck = bank.triviaDeck(settings, _rnd);
    final plan = planRounds(settings.length.rounds, _rnd);
    final teamMap = settings.mode == GameMode.teams ? teams : <int, Team>{};
    state = GameState(
      settings: settings,
      roster: roster,
      teams: teamMap,
      stats: {for (final p in roster) p.id: const PlayerStats()},
      plan: plan,
      roundIndex: 0,
      turnOrder: turnOrderFor(roster, teamMap, 0),
      turnIndex: 0,
      phase: GamePhase.roundIntro,
    );
  }

  /// Round intro → hand the phone to the first player.
  void beginRound() => state = state!.copyWith(phase: GamePhase.passPhone);

  /// The player has the phone: deal their question.
  void beginTurn() {
    final s = state!;
    state = s.copyWith(phase: GamePhase.turn, trivia: s.round == RoundType.trivia ? _triviaDeck!.draw() : null);
  }

  /// Records a trivia answer. [secondsLeft] is null when time ran out.
  int recordTrivia({required bool correct, required int? secondsLeft, required int millis}) {
    final s = state!;
    final points = correct ? triviaPoints(secondsLeft ?? 0) : 0;
    final p = s.currentPlayer;
    state = s.copyWith(
      stats: {
        ...s.stats,
        p.id: s.stats[p.id]!.add(points: points, correct: correct, millis: millis),
      },
    );
    return points;
  }

  /// After a turn: next player, or the round's scoreboard, or the end.
  void endTurn() {
    final s = state!;
    if (!s.isLastTurn) {
      state = s.copyWith(turnIndex: s.turnIndex + 1, phase: GamePhase.passPhone);
    } else {
      state = s.copyWith(phase: s.isLastRound ? GamePhase.finished : GamePhase.roundScores);
    }
  }

  void nextRound() {
    final s = state!;
    final r = s.roundIndex + 1;
    state = s.copyWith(roundIndex: r, turnIndex: 0, turnOrder: turnOrderFor(s.roster, s.teams, r), phase: GamePhase.roundIntro);
  }

  void quit() => state = null;

  // Rules, exposed for tests -------------------------------------------

  /// Speed scoring (GAME_DESIGN.md §4): faster right answers earn more.
  static int triviaPoints(int secondsLeft) => 100 + secondsLeft * 10;

  /// Picks a round type per round, never the same type twice in a row when
  /// there is more than one to choose from.
  static List<RoundType> planRounds(int count, Random rnd, [List<RoundType>? available]) {
    final types = available ?? RoundType.values.where((t) => t.implemented).toList();
    final plan = <RoundType>[];
    for (var i = 0; i < count; i++) {
      final options = types.length > 1 && plan.isNotEmpty ? types.where((t) => t != plan.last).toList() : types;
      plan.add(options[rnd.nextInt(options.length)]);
    }
    return plan;
  }

  /// Everyone plays once per round. The starting player rotates each round;
  /// in team mode the teams alternate turns and the starting team swaps.
  static List<Player> turnOrderFor(List<Player> roster, Map<int, Team> teams, int round) {
    List<Player> rotate(List<Player> l) => l.isEmpty ? l : [...l.skip(round % l.length), ...l.take(round % l.length)];
    if (teams.isEmpty) return rotate(roster);
    final first = round.isEven ? Team.coffee : Team.tea;
    final a = rotate(roster.where((p) => teams[p.id] == first).toList());
    final b = rotate(roster.where((p) => teams[p.id] == first.other).toList());
    return [
      for (var i = 0; i < max(a.length, b.length); i++) ...[if (i < a.length) a[i], if (i < b.length) b[i]],
    ];
  }

  /// Random, balanced split into two teams.
  static Map<int, Team> splitTeams(List<Player> roster, Random rnd) {
    final shuffled = [...roster]..shuffle(rnd);
    return {for (final (i, p) in shuffled.indexed) p.id: i.isEven ? Team.coffee : Team.tea};
  }
}

final gameProvider = NotifierProvider<GameController, GameState?>(GameController.new);
