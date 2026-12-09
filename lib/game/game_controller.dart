import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/question_bank.dart';
import '../content/seen_store.dart';
import 'models.dart';

/// Where the سهرة is right now. The game screen shows one view per phase.
///
/// Per-turn rounds (trivia, مثّلها) go passPhone → turn for every player.
/// Group rounds (مين فينا، كمّل المثل) run their own flow in [playing].
/// [wheel] is the عجلة الحكم interlude after every second round.
enum GamePhase { roundIntro, passPhone, turn, playing, roundScores, wheel, finished }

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

/// The outcome of one مين فينا question.
@immutable
class VoteResult {
  const VoteResult({required this.counts, required this.chosen, required this.majorityVoters});

  /// Votes per player id, only for players who got any.
  final Map<int, int> counts;

  /// The player ids with the most votes (more than one on a tie). Empty when
  /// nobody got two votes: the group did not agree on anyone.
  final List<int> chosen;

  /// Voters who picked one of [chosen]: they "know the group".
  final Set<int> majorityVoters;

  int get total => counts.values.fold(0, (a, b) => a + b);
  int get top => chosen.isEmpty ? 0 : counts[chosen.first]!;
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
    this.wheelPlayer,
    this.golden = false,
    this.twist,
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

  /// Who spins عجلة الحكم (set when the wheel comes up).
  final Player? wheelPlayer;

  /// The current trivia turn is the round's ⭐ golden question: double points.
  final bool golden;

  /// The current مثّلها turn's twist, if it has one.
  final ActTwist? twist;

  /// The last round counts double, so nobody is out of it until the end.
  int get multiplier => isLastRound && plan.length > 1 ? 2 : 1;

  bool get isTeams => settings.mode == GameMode.teams;
  RoundType get round => plan[roundIndex];
  int get roundCount => plan.length;
  bool get isLastRound => roundIndex == plan.length - 1;
  bool get isLastTurn => turnIndex == turnOrder.length - 1;
  Player get currentPlayer => turnOrder[turnIndex];
  Team? teamOf(Player p) => teams[p.id];
  int scoreOf(Player p) => stats[p.id]?.score ?? 0;
  Player playerById(int id) => roster.firstWhere((p) => p.id == id);

  /// Whether عجلة الحكم follows this round's scoreboard.
  bool get wheelAfterThisRound => settings.wheel && GameController.wheelDue(roundIndex, roundCount);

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
    Player? wheelPlayer,
    bool? golden,
    Object? twist = _keep,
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
    wheelPlayer: wheelPlayer ?? this.wheelPlayer,
    golden: golden ?? this.golden,
    twist: identical(twist, _keep) ? this.twist : twist as ActTwist?,
  );

  static const _keep = Object();
}

/// The round engine: plans rounds, orders turns, deals content, keeps score.
class GameController extends Notifier<GameState?> {
  GameController({Random? random}) : _rnd = random ?? Random();

  final Random _rnd;
  QuestionDeck<TriviaItem>? _trivia;
  QuestionDeck<WhoItem>? _who;
  QuestionDeck<ActWord>? _words;
  QuestionDeck<ProverbItem>? _proverbs;
  QuestionDeck<DareItem>? _dares;
  int _goldenTurn = -1;

  // Scoring (GAME_DESIGN.md §4), all on the trivia scale of ~100 a hit.
  static const whoPoints = 100;
  static const actPoints = 100;
  static const proverbPoints = 150;
  static const skipDareCost = 100;

  /// A word guessed under a مثّلها twist is worth this instead of [actPoints].
  static const twistPoints = 150;
  static const twistChance = .4;

  /// Questions per مين فينا round and proverbs per كمّل المثل round.
  static const whoQuestions = 3;
  static const proverbsPerRound = 5;

  @override
  GameState? build() => null;

  /// [seen] remembers played content across games, so fresh items come first.
  void start({
    required List<Player> roster,
    required GameSettings settings,
    required Map<int, Team> teams,
    required QuestionBank bank,
    SeenStore? seen,
  }) {
    assert(roster.length >= minPlayers && roster.length <= maxPlayers);
    _trivia = QuestionBank.deckFor(bank.trivia, settings, _rnd, seen);
    _who = QuestionBank.deckFor(bank.who, settings, _rnd, seen);
    _words = QuestionBank.deckFor(bank.words, settings, _rnd, seen);
    _proverbs = QuestionBank.deckFor(bank.proverbs, settings, _rnd, seen);
    _dares = QuestionBank.deckFor(bank.dares, settings, _rnd, seen);
    var available = [
      for (final t in RoundType.values)
        if (t.plannable && _hasContent(t) && settings.rounds.contains(t)) t,
    ];
    if (available.isEmpty) {
      available = [
        for (final t in RoundType.values)
          if (t.plannable && _hasContent(t)) t,
      ];
    }
    final plan = planRounds(settings.length.rounds, _rnd, available);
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

  bool _hasContent(RoundType t) =>
      switch (t) {
        RoundType.trivia => _trivia!.size,
        RoundType.whoAmongUs => _who!.size,
        RoundType.actIt => _words!.size,
        RoundType.proverb => _proverbs!.size,
        RoundType.wheel => _dares!.size,
      } >
      0;

  // Dealing -------------------------------------------------------------

  List<WhoItem> drawWho([int n = whoQuestions]) => _who!.drawMany(n);
  ActWord drawWord() => _words!.draw();
  List<ProverbItem> drawProverbs([int n = proverbsPerRound]) => _proverbs!.drawMany(n);
  List<DareItem> drawDares(int n) => _dares!.drawMany(min(n, _dares!.size));

  // Flow ----------------------------------------------------------------

  /// Round intro → the first hand-off, or the group round itself.
  void beginRound() {
    final s = state!;
    // One player per trivia round gets the golden question.
    _goldenTurn = s.round == RoundType.trivia ? _rnd.nextInt(s.turnOrder.length) : -1;
    state = s.copyWith(phase: s.round.perTurn ? GamePhase.passPhone : GamePhase.playing);
  }

  /// The player has the phone: deal their question, and maybe a surprise.
  void beginTurn() {
    final s = state!;
    final trivia = s.round == RoundType.trivia;
    final act = s.round == RoundType.actIt;
    state = s.copyWith(
      phase: GamePhase.turn,
      trivia: trivia ? _trivia!.draw() : null,
      golden: trivia && s.turnIndex == _goldenTurn,
      twist: act ? _nextTwist(s.twist) : null,
    );
  }

  /// A twist on about 40% of مثّلها turns, never the same one twice running.
  ActTwist? _nextTwist(ActTwist? last) {
    if (_rnd.nextDouble() >= twistChance) return null;
    final options = ActTwist.values.where((t) => t != last).toList();
    return options[_rnd.nextInt(options.length)];
  }

  /// After a turn: next player, or the round's scoreboard, or the end.
  void endTurn() {
    final s = state!;
    if (!s.isLastTurn) {
      state = s.copyWith(turnIndex: s.turnIndex + 1, phase: GamePhase.passPhone);
    } else {
      finishRound();
    }
  }

  /// A round is over: show the scores, or the winner after the last one.
  void finishRound() {
    final s = state!;
    state = s.copyWith(phase: s.isLastRound ? GamePhase.finished : GamePhase.roundScores);
  }

  /// From the scoreboard: spin the wheel if it is due, else the next round.
  void afterScores() {
    final s = state!;
    if (s.wheelAfterThisRound) {
      state = s.copyWith(phase: GamePhase.wheel, wheelPlayer: wheelSpinner(s, _rnd));
    } else {
      nextRound();
    }
  }

  void nextRound() {
    final s = state!;
    final r = s.roundIndex + 1;
    state = s.copyWith(roundIndex: r, turnIndex: 0, turnOrder: turnOrderFor(s.roster, s.teams, r), phase: GamePhase.roundIntro);
  }

  void quit() => state = null;

  // Scoring -------------------------------------------------------------

  void _update(Map<int, PlayerStats Function(PlayerStats)> changes) {
    final s = state!;
    state = s.copyWith(stats: {...s.stats, for (final e in changes.entries) e.key: e.value(s.stats[e.key]!)});
  }

  /// Records a trivia answer. [secondsLeft] is null when time ran out.
  int recordTrivia({required bool correct, required int? secondsLeft, required int millis}) {
    final s = state!;
    final points = correct ? triviaPoints(secondsLeft ?? 0) * s.multiplier * (s.golden ? 2 : 1) : 0;
    _update({state!.currentPlayer.id: (st) => st.add(points: points, correct: correct, millis: millis)});
    return points;
  }

  /// Records one مين فينا question. [votes] maps voter id → chosen id.
  VoteResult recordWho(Map<int, int> votes) {
    final r = tallyVotes(votes);
    final points = whoPoints * state!.multiplier;
    _update({
      for (final p in state!.roster)
        p.id: (st) => st.copyWith(
          score: st.score + (r.majorityVoters.contains(p.id) ? points : 0),
          majorityVotes: st.majorityVotes + (r.majorityVoters.contains(p.id) ? 1 : 0),
          votesReceived: st.votesReceived + (r.counts[p.id] ?? 0),
        ),
    });
    return r;
  }

  /// The current player guessed [guessed] words in their مثّلها turn.
  int recordAct(int guessed) {
    final s = state!;
    final points = guessed * (s.twist == null ? actPoints : twistPoints) * s.multiplier;
    _update({state!.currentPlayer.id: (st) => st.copyWith(score: st.score + points, wordsGuessed: st.wordsGuessed + guessed)});
    return points;
  }

  /// [winner] shouted the proverb's end first (null: nobody got it).
  int recordProverb(Player? winner) {
    if (winner == null) return 0;
    final points = proverbPoints * state!.multiplier;
    _update({winner.id: (st) => st.copyWith(score: st.score + points, proverbsWon: st.proverbsWon + 1)});
    return points;
  }

  /// The wheel's dare was done, or skipped with "أعفيني" for a cost.
  void recordDare(Player p, {required bool skipped}) {
    _update({
      p.id: (st) => skipped
          ? st.copyWith(score: max(0, st.score - skipDareCost), daresSkipped: st.daresSkipped + 1)
          : st.copyWith(daresDone: st.daresDone + 1),
    });
  }

  // Rules, exposed for tests -------------------------------------------

  /// Speed scoring (GAME_DESIGN.md §4): faster right answers earn more.
  static int triviaPoints(int secondsLeft) => 100 + secondsLeft * 10;

  /// عجلة الحكم comes after every second round, but never after the last:
  /// the winner reveal ends the night.
  static bool wheelDue(int roundIndex, int roundCount) => roundIndex.isOdd && roundIndex < roundCount - 1;

  static VoteResult tallyVotes(Map<int, int> votes) {
    final counts = <int, int>{};
    for (final c in votes.values) {
      counts[c] = (counts[c] ?? 0) + 1;
    }
    final top = counts.values.fold(0, max);
    final chosen = top < 2
        ? <int>[]
        : [
            for (final e in counts.entries)
              if (e.value == top) e.key,
          ];
    return VoteResult(
      counts: counts,
      chosen: chosen,
      majorityVoters: {
        for (final e in votes.entries)
          if (chosen.contains(e.value)) e.key,
      },
    );
  }

  /// The lowest scorer spins the wheel. In team mode: the weakest member of
  /// the trailing team. Ties are broken at random.
  static Player wheelSpinner(GameState s, Random rnd) {
    var pool = s.roster;
    if (s.isTeams) {
      final trailing = s.standings.last;
      if (trailing.players.isNotEmpty && s.standings.first.score != trailing.score) pool = trailing.players;
    }
    final low = pool.map(s.scoreOf).reduce(min);
    final lowest = pool.where((p) => s.scoreOf(p) == low).toList();
    return lowest[rnd.nextInt(lowest.length)];
  }

  /// Picks a round type per round, never the same type twice in a row when
  /// there is more than one to choose from. With enough rounds, every type
  /// shows up before any repeats.
  static List<RoundType> planRounds(int count, Random rnd, [List<RoundType>? available]) {
    final types = available ?? RoundType.values.where((t) => t.plannable).toList();
    final plan = <RoundType>[];
    var bag = <RoundType>[];
    for (var i = 0; i < count; i++) {
      if (bag.isEmpty) bag = [...types]..shuffle(rnd);
      var pick = bag.indexWhere((t) => plan.isEmpty || t != plan.last || types.length == 1);
      if (pick < 0) {
        // Only the last type is left in the bag: refill so it is not repeated.
        bag = [
          ...bag,
          ...([...types]..shuffle(rnd)),
        ];
        pick = bag.indexWhere((t) => t != plan.last);
      }
      plan.add(bag.removeAt(pick));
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
