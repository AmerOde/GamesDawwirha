import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/question_bank.dart';
import '../content/seen_store.dart';
import '../core/telemetry.dart';
import 'models.dart';

/// Where the سهرة is right now. The game screen shows one view per phase.
///
/// Per-turn rounds (trivia, مثّلها) go passPhone → turn for every player.
/// Group rounds (مين فينا، كمّل المثل) run their own flow in [playing].
/// [wheel] is the عجلة الحكم interlude after every second round, [duel] the
/// ⚔️ الثأر interlude. [bet] comes before the last round and [betReveal]
/// after it, before the winner.
enum GamePhase { roundIntro, passPhone, turn, playing, roundScores, wheel, duel, bet, betReveal, finished }

/// A row on a scoreboard: a player in solo mode, a team in team mode.
@immutable
class Standing {
  const Standing({required this.label, required this.emoji, required this.color, required this.score, required this.players, this.avatar});
  final String label;
  final String emoji;
  final String? avatar;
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
    this.duel,
    this.bets = const {},
    this.betBase = const {},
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

  /// The two players in the current ⚔️ duel (its question is [trivia]).
  final (Player, Player)? duel;

  /// 💰 Bets by player id, and everyone's score when the last round began.
  final Map<int, Bet> bets;
  final Map<int, int> betBase;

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

  /// Whether a ⚔️ duel follows this round's scoreboard.
  bool get duelAfterThisRound => settings.duels && GameController.duelDue(roundIndex, roundCount);

  /// Whether the 💰 bets come before the last round.
  bool get betsOn => settings.bets && plan.length > 1;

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
        for (final p in roster) Standing(label: p.name, emoji: p.emoji, avatar: p.avatar, color: p.color, score: scoreOf(p), players: [p]),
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
    Object? duel = _keep,
    Map<int, Bet>? bets,
    Map<int, int>? betBase,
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
    duel: identical(duel, _keep) ? this.duel : duel as (Player, Player)?,
    bets: bets ?? this.bets,
    betBase: betBase ?? this.betBase,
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
  QuestionDeck<TriviaItem>? _dialects;
  int _goldenTurn = -1;
  Stopwatch _played = clock.stopwatch();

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

  /// ✋ challenges per round.
  static const fingerChallenges = 4;

  /// Turns per round for a player alone.
  static const soloTurns = 5;

  /// ⚔️ The duel's winner gets this, and the loser loses as much (not below 0).
  static const duelSwing = 100;

  /// 💰 A player with no points bets this for free.
  static const freeBet = 100;

  @override
  GameState? build() => null;

  /// [seen] remembers played content across games, so fresh items come first.
  void start({required List<Player> roster, required GameSettings settings, required Map<int, Team> teams, required QuestionBank bank, SeenStore? seen}) {
    assert(roster.length >= minPlayers && roster.length <= maxPlayers);
    settings = settings.fitTo(roster.length);
    _trivia = QuestionBank.deckFor(bank.trivia, settings, _rnd, seen);
    _who = QuestionBank.deckFor(bank.who, settings, _rnd, seen);
    _words = QuestionBank.deckFor(bank.words, settings, _rnd, seen);
    _proverbs = QuestionBank.deckFor(bank.proverbs, settings, _rnd, seen);
    _dares = QuestionBank.deckFor(bank.dares, settings, _rnd, seen);
    _dialects = QuestionBank.deckFor(bank.dialects, settings, _rnd, seen);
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
    _played = clock.stopwatch()..start();
    Telemetry.event('party_start', {
      'players': roster.length,
      'mode': settings.mode.name,
      'length': settings.length.name,
      'pack': settings.pack.name,
      'rounds': plan.length,
    });
  }

  bool _hasContent(RoundType t) =>
      switch (t) {
        RoundType.trivia => _trivia!.size,
        RoundType.whoAmongUs => _who!.size,
        RoundType.actIt => _words!.size,
        RoundType.proverb => _proverbs!.size,
        RoundType.wheel => _dares!.size,
        RoundType.fingers => 1,
        RoundType.dialect => _dialects!.size,
      } >
      0;

  // Dealing -------------------------------------------------------------

  List<WhoItem> drawWho([int n = whoQuestions]) => _who!.drawMany(n);
  ActWord drawWord() => _words!.draw();
  List<ProverbItem> drawProverbs([int n = proverbsPerRound]) => _proverbs!.drawMany(n);
  List<DareItem> drawDares(int n) => _dares!.drawMany(min(n, _dares!.size));

  /// A ✋ round: starts with ⚡ to teach the idea, then a mix.
  List<FingerGame> drawFingerGames() => fingerGamesFor(_rnd);

  // Flow ----------------------------------------------------------------

  /// Round intro → the first hand-off, or the group round itself.
  void beginRound() {
    final s = state!;
    Telemetry.event('round_start', {'round': s.round.name, 'number': s.roundIndex + 1});
    // One player per trivia round gets the golden question.
    _goldenTurn = s.round == RoundType.trivia ? _rnd.nextInt(s.turnOrder.length) : -1;
    state = s.copyWith(phase: s.round.perTurn ? GamePhase.passPhone : GamePhase.playing);
    // Alone there is nobody to hand the phone to.
    if (s.round.perTurn && s.roster.length == 1) beginTurn();
  }

  /// The trivia level for a round: 1 in the first third of the night, 2 in
  /// the middle, 3 in the last third.
  static int triviaLevel(int roundIndex, int roundCount) {
    if (roundCount <= 1) return 2;
    final p = roundIndex / (roundCount - 1);
    return p < 1 / 3 ? 1 : (p < 2 / 3 ? 2 : 3);
  }

  /// The player has the phone: deal their question, and maybe a surprise.
  void beginTurn() {
    final s = state!;
    final trivia = s.round == RoundType.trivia;
    final dialect = s.round == RoundType.dialect;
    final act = s.round == RoundType.actIt;
    final golden = trivia && s.turnIndex == _goldenTurn;
    // Easy questions early in the night, hard ones near the end (and for the
    // golden question).
    final level = golden ? 3 : triviaLevel(s.roundIndex, s.roundCount);
    state = s.copyWith(
      phase: GamePhase.turn,
      trivia: trivia
          ? _trivia!.draw(prefer: (q) => q.level == level)
          : dialect
          ? _dialects!.draw()
          : null,
      golden: golden,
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
      if (s.roster.length == 1) beginTurn();
    } else {
      finishRound();
    }
  }

  /// A round is over: show the scores, or (after the last one) the bets,
  /// then the winner.
  void finishRound() {
    final s = state!;
    if (!s.isLastRound) {
      state = s.copyWith(phase: GamePhase.roundScores);
    } else if (s.bets.isNotEmpty) {
      state = s.copyWith(phase: GamePhase.betReveal);
    } else {
      _finish();
    }
  }

  void _finish() {
    final s = state!;
    state = s.copyWith(phase: GamePhase.finished);
    Telemetry.event('party_finish', {'players': s.roster.length, 'rounds': s.roundCount, 'minutes': _played.elapsed.inMinutes});
  }

  /// From the scoreboard: spin the wheel or start a duel if one is due,
  /// else the next round.
  void afterScores() {
    final s = state!;
    if (s.wheelAfterThisRound) {
      state = s.copyWith(phase: GamePhase.wheel, wheelPlayer: wheelSpinner(s, _rnd));
    } else if (s.duelAfterThisRound && _trivia!.size > 0) {
      state = s.copyWith(phase: GamePhase.duel, duel: duelPair(s, _rnd), trivia: _trivia!.draw());
    } else {
      nextRound();
    }
  }

  /// The next round's intro, or the 💰 bets first when it is the last one.
  void nextRound() {
    final s = state!;
    final r = s.roundIndex + 1;
    final last = r == s.plan.length - 1;
    state = s.copyWith(
      roundIndex: r,
      turnIndex: 0,
      turnOrder: turnOrderFor(s.roster, s.teams, r),
      phase: last && s.betsOn ? GamePhase.bet : GamePhase.roundIntro,
      duel: null,
    );
  }

  /// Everyone has bet: remember the scores, then the last round.
  void placeBets(Map<int, Bet> bets) {
    final s = state!;
    state = s.copyWith(bets: bets, betBase: {for (final p in s.roster) p.id: s.scoreOf(p)}, phase: GamePhase.roundIntro);
  }

  /// Pays out the bets and shows the winner.
  void settleBets() {
    final s = state!;
    final delta = betOutcome(s);
    _update({for (final e in delta.entries) e.key: (st) => st.copyWith(score: max(0, st.score + e.value), betsWon: st.betsWon + (e.value > 0 ? 1 : 0))});
    _finish();
  }

  /// Leaves the سهرة, finished or not.
  void quit() {
    final s = state;
    if (s != null && s.phase != GamePhase.finished) {
      Telemetry.event('party_quit', {
        'round': s.round.name,
        'number': s.roundIndex + 1,
        'rounds': s.roundCount,
        'at': s.phase.name,
        'minutes': _played.elapsed.inMinutes,
      });
    }
    state = null;
  }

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

  /// [winner] owned the winning finger in a ✋ challenge (null: nobody won).
  int recordFinger(FingerGame game, Player? winner) {
    if (winner == null) return 0;
    final points = game.points * state!.multiplier;
    _update({winner.id: (st) => st.copyWith(score: st.score + points, fingersWon: st.fingersWon + 1)});
    return points;
  }

  /// [winner] answered the ⚔️ duel first (null: nobody did). The winner
  /// gains [duelSwing]; the other loses as much, but never goes below zero.
  void recordDuel(Player? winner) {
    final pair = state!.duel!;
    if (winner == null) return;
    final loser = winner == pair.$1 ? pair.$2 : pair.$1;
    _update({
      winner.id: (st) => st.copyWith(score: st.score + duelSwing, duelsWon: st.duelsWon + 1),
      loser.id: (st) => st.copyWith(score: max(0, st.score - duelSwing)),
    });
  }

  /// The wheel's dare was done, or skipped with "أعفيني" for a cost.
  void recordDare(Player p, {required bool skipped}) {
    _update({
      p.id: (st) => skipped ? st.copyWith(score: max(0, st.score - skipDareCost), daresSkipped: st.daresSkipped + 1) : st.copyWith(daresDone: st.daresDone + 1),
    });
  }

  // Rules, exposed for tests -------------------------------------------

  /// Speed scoring (GAME_DESIGN.md §4): faster right answers earn more.
  static int triviaPoints(int secondsLeft) => 100 + secondsLeft * 10;

  /// عجلة الحكم comes after every second round, but never after the last:
  /// the winner reveal ends the night.
  static bool wheelDue(int roundIndex, int roundCount) => roundIndex.isOdd && roundIndex < roundCount - 1;

  /// ⚔️ comes after the even rounds the wheel skips: after round 1 of a
  /// short night, then after rounds 3, 5 and 7. Never after the last.
  static bool duelDue(int roundIndex, int roundCount) => roundIndex.isEven && roundIndex < roundCount - 1 && (roundIndex > 0 || roundCount <= 3);

  /// The two closest scores face off. In team mode, one player from each
  /// team. Ties are broken at random.
  static (Player, Player) duelPair(GameState s, Random rnd) {
    final pairs = <(Player, Player)>[
      for (final (i, a) in s.roster.indexed)
        for (final b in s.roster.skip(i + 1))
          if (!s.isTeams || s.teams[a.id] != s.teams[b.id]) (a, b),
    ];
    if (pairs.isEmpty) return (s.roster[0], s.roster[1]);
    int gap((Player, Player) p) => (s.scoreOf(p.$1) - s.scoreOf(p.$2)).abs();
    final best = pairs.map(gap).reduce(min);
    final closest = pairs.where((p) => gap(p) == best).toList();
    return closest[rnd.nextInt(closest.length)];
  }

  /// The ✋ challenges of one round: ⚡ first to teach the idea, then the
  /// rest in a random order.
  static List<FingerGame> fingerGamesFor(Random rnd) => [
    FingerGame.reaction,
    ...([FingerGame.bomb, FingerGame.luck, rnd.nextBool() ? FingerGame.reaction : FingerGame.bomb]..shuffle(rnd)),
  ];

  /// Points won in the last round, per player id.
  static Map<int, int> lastRoundGains(GameState s) => {for (final p in s.roster) p.id: s.scoreOf(p) - (s.betBase[p.id] ?? 0)};

  /// Who won the last round: player ids (solo) or teams (team mode). Empty
  /// when nobody scored, and then every bet is called off.
  static ({Set<int> players, Set<Team> teams}) lastRoundWinners(GameState s) {
    final gains = lastRoundGains(s);
    if (s.isTeams) {
      final byTeam = {for (final t in Team.values) t: s.roster.where((p) => s.teams[p.id] == t).fold(0, (a, p) => a + gains[p.id]!)};
      final top = byTeam.values.reduce(max);
      return (
        players: const {},
        teams: top <= 0
            ? const {}
            : {
                for (final e in byTeam.entries)
                  if (e.value == top) e.key,
              },
      );
    }
    final top = gains.values.reduce(max);
    return (
      players: top <= 0
          ? const {}
          : {
              for (final e in gains.entries)
                if (e.value == top) e.key,
            },
      teams: const {},
    );
  }

  /// What each bet pays: +amount when the pick won the last round, −amount
  /// when it did not (free bets only win). Nothing when nobody scored.
  static Map<int, int> betOutcome(GameState s) {
    final w = lastRoundWinners(s);
    if (w.players.isEmpty && w.teams.isEmpty) return {for (final id in s.bets.keys) id: 0};
    return {
      for (final e in s.bets.entries)
        e.key: switch (e.value) {
          final b when b.amount == 0 => 0,
          final b when w.players.contains(b.player) || w.teams.contains(b.team) => b.amount,
          final b when b.free => 0,
          final b => -b.amount,
        },
    };
  }

  /// The amounts a player can bet: nothing, a quarter, half, or everything,
  /// rounded to tens. A player with no points gets a free [freeBet].
  static List<int> betChoices(int score) {
    if (score <= 0) return const [freeBet];
    int r(double v) => (v / 10).round() * 10;
    return {0, r(score / 4), r(score / 2), score}.toList();
  }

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
    if (teams.isEmpty) {
      // A small group still gets a proper round: alone, [soloTurns] goes;
      // two players take two turns each.
      final reps = switch (roster.length) {
        1 => soloTurns,
        2 => 2,
        _ => 1,
      };
      final order = rotate(roster);
      return [for (var i = 0; i < reps; i++) ...order];
    }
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
