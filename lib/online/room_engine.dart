import 'dart:math';

import '../cases/case_file.dart';
import '../content/question_bank.dart';
import '../game/models.dart';
import 'room_state.dart';

/// The content an online game deals from.
class RoomContent {
  RoomContent({required QuestionBank bank, required this.cases, GameSettings settings = const GameSettings(), Random? rnd})
    : _rnd = rnd ?? Random(),
      proverbEnds = bank.proverbs.map((p) => p.end).toSet().toList() {
    trivia = QuestionBank.deckFor(bank.trivia, settings, _rnd);
    who = QuestionBank.deckFor(bank.who, settings, _rnd);
    proverbs = QuestionBank.deckFor(bank.proverbs, settings, _rnd);
    words = QuestionBank.deckFor(bank.words, settings, _rnd);
  }

  final Random _rnd;
  final List<CaseFile> cases;
  final List<String> proverbEnds;
  late final QuestionDeck<TriviaItem> trivia;
  late final QuestionDeck<WhoItem> who;
  late final QuestionDeck<ProverbItem> proverbs;
  late final QuestionDeck<ActWord> words;

  CaseFile pickCase() => cases[_rnd.nextInt(cases.length)];
}

/// Runs an online game on the host's phone. Pure logic with an explicit
/// clock ([now] in milliseconds), so it is easy to test; the host screen
/// publishes [state] after every change.
class RoomEngine {
  RoomEngine({required String code, required RoomPlayer host, required this.content, Random? rnd})
    : _rnd = rnd ?? Random(),
      state = RoomState(code: code, hostId: host.id, players: [host]);

  final RoomContent content;
  final Random _rnd;
  RoomState state;

  static const maxPlayers = 10;
  static const minPlayers = 2;

  static const triviaSeconds = 15;
  static const proverbSeconds = 12;
  static const whoSeconds = 20;
  static const actSeconds = 60;
  static const mysterySeconds = 180;

  static const triviaQuestions = 5;
  static const proverbQuestions = 5;
  static const whoQuestions = 3;
  static const maxActors = 6;

  static const whoPoints = 100;
  static const actPoints = 100;
  static const mysteryPoints = 200;

  /// Trivia and proverbs: 100, plus 10 for every second left.
  static int speedPoints(int secondsLeft) => 100 + secondsLeft * 10;

  int _startedAt = 0;
  final _picks = <String, dynamic>{};
  final _answerMs = <String, int>{};
  final _actGains = <String, int>{};
  List<String> _actors = const [];
  CaseFile? _case;

  /// The case being played, for the culprit at the reveal.
  CaseFile? get currentCase => _case;

  bool get canStart => state.phase == RoomPhase.lobby && state.players.length >= minPlayers;

  // Lobby ------------------------------------------------------------------

  /// Adds a player, or updates one who joins again. Late joiners are refused
  /// once the game started, unless they were in it already.
  bool join(String id, String name, String emoji) {
    final known = state.player(id);
    if (known != null) {
      state = state.copyWith(
        players: [
          for (final p in state.players) p.id == id ? RoomPlayer(id: id, name: name, emoji: emoji, color: p.color, score: p.score) : p,
        ],
      );
      return true;
    }
    if (state.phase != RoomPhase.lobby || state.players.length >= maxPlayers) return false;
    final used = state.players.map((p) => p.color).toSet();
    final color = List.generate(playerColors.length, (i) => i).firstWhere((i) => !used.contains(i), orElse: () => 0);
    state = state.copyWith(
      players: [
        ...state.players,
        RoomPlayer(id: id, name: name, emoji: emoji, color: color),
      ],
    );
    return true;
  }

  void leave(String id) {
    if (state.phase != RoomPhase.lobby || id == state.hostId) return;
    state = state.copyWith(players: state.players.where((p) => p.id != id).toList());
  }

  void start(List<OnlineRound> plan) {
    if (!canStart || plan.isEmpty) return;
    state = state.copyWith(plan: plan, round: 0);
    _intro();
  }

  // Flow -------------------------------------------------------------------

  void _intro() {
    final r = state.currentRound!;
    final steps = switch (r) {
      OnlineRound.trivia => triviaQuestions,
      OnlineRound.proverb => proverbQuestions,
      OnlineRound.who => whoQuestions,
      OnlineRound.act => min(maxActors, state.players.length),
      OnlineRound.mystery => 1,
    };
    if (r == OnlineRound.act) {
      _actors = [for (final p in state.players) p.id]..shuffle(_rnd);
    }
    state = state.copyWith(phase: RoomPhase.intro, step: 0, steps: steps, clearPrompt: true, answered: [], picks: {}, gains: {});
  }

  /// The host taps "next": from the round intro, the reveal or the scores.
  void next(int now) {
    switch (state.phase) {
      case RoomPhase.intro:
        _beginStep(now);
      case RoomPhase.reveal:
        if (state.step + 1 < state.steps) {
          state = state.copyWith(step: state.step + 1);
          _beginStep(now);
        } else {
          state = state.copyWith(phase: RoomPhase.scores, clearPrompt: true, answered: [], picks: {}, gains: {});
        }
      case RoomPhase.scores:
        if (state.round + 1 < state.plan.length) {
          state = state.copyWith(round: state.round + 1);
          _intro();
        } else {
          state = state.copyWith(phase: RoomPhase.finished);
        }
      case RoomPhase.question:
      case RoomPhase.act:
        // The host may cut a question or a turn short.
        _finishStep();
      case RoomPhase.lobby:
      case RoomPhase.finished:
        break;
    }
  }

  void _beginStep(int now) {
    _picks.clear();
    _answerMs.clear();
    _actGains.clear();
    _startedAt = now;
    final r = state.currentRound!;
    final (prompt, seconds) = switch (r) {
      OnlineRound.trivia => (_triviaPrompt(), triviaSeconds),
      OnlineRound.proverb => (_proverbPrompt(), proverbSeconds),
      OnlineRound.who => (Prompt(kind: 'vote', text: content.who.draw().text), whoSeconds),
      OnlineRound.act => (_actPrompt(_actors[state.step]), actSeconds),
      OnlineRound.mystery => (Prompt(kind: 'mystery', caseId: (_case = content.pickCase()).id), mysterySeconds),
    };
    state = state.copyWith(
      phase: r == OnlineRound.act ? RoomPhase.act : RoomPhase.question,
      prompt: prompt,
      seconds: seconds,
      answered: [],
      picks: {},
      gains: {},
    );
  }

  Prompt _triviaPrompt() {
    final q = content.trivia.draw();
    final options = [q.answer, ...q.wrong.take(3)]..shuffle(_rnd);
    return Prompt(kind: 'choice', text: q.text, label: q.categoryLabel, options: options, answer: options.indexOf(q.answer));
  }

  Prompt _proverbPrompt() {
    final p = content.proverbs.draw();
    final others = content.proverbEnds.where((e) => e != p.end).toList()..shuffle(_rnd);
    final options = [p.end, ...others.take(3)]..shuffle(_rnd);
    return Prompt(kind: 'choice', text: p.start, label: p.regionLabel, options: options, answer: options.indexOf(p.end));
  }

  Prompt _actPrompt(String actor, [List<String> guessed = const []]) {
    final w = content.words.draw();
    return Prompt(kind: 'act', actor: actor, word: w.text, label: w.categoryLabel, guessed: guessed);
  }

  // Messages ---------------------------------------------------------------

  /// A message from a phone: join, leave, an answer, or the actor's call.
  void receive(String from, Map<String, dynamic> msg, int now) {
    switch (msg['type']) {
      case 'join':
        join(from, msg['name'] as String, msg['emoji'] as String);
      case 'leave':
        leave(from);
      case 'answer':
        _answer(from, msg['step'] as String?, msg['value'], now);
      case 'act':
        _act(from, msg['step'] as String?, msg['got'] as String?);
    }
  }

  void _answer(String from, String? step, Object? value, int now) {
    if (state.phase != RoomPhase.question || step != state.stepKey || state.player(from) == null) return;
    if (_picks.containsKey(from) || value == null) return;
    _picks[from] = value;
    _answerMs[from] = now - _startedAt;
    state = state.copyWith(answered: [...state.answered, from]);
    if (_picks.length >= state.players.length) _finishStep();
  }

  /// The actor's phone: [got] is who guessed the word, or null to skip it.
  void _act(String from, String? step, String? got) {
    final p = state.prompt;
    if (state.phase != RoomPhase.act || step != state.stepKey || p == null || from != p.actor) return;
    var guessed = p.guessed;
    if (got != null && got != from && state.player(got) != null) {
      _actGains[got] = (_actGains[got] ?? 0) + actPoints;
      _actGains[from] = (_actGains[from] ?? 0) + actPoints;
      guessed = [...guessed, '${p.word} (${state.player(got)!.name})'];
    }
    state = state.copyWith(prompt: _actPrompt(from, guessed), gains: Map.of(_actGains));
  }

  /// Ends the question when its time is up.
  void tick(int now) {
    if ((state.phase == RoomPhase.question || state.phase == RoomPhase.act) && now - _startedAt >= state.seconds * 1000) {
      _finishStep();
    }
  }

  // Scoring ----------------------------------------------------------------

  void _finishStep() {
    final gains = switch (state.currentRound!) {
      OnlineRound.trivia || OnlineRound.proverb => _choiceGains(),
      OnlineRound.who => whoGains(Map.of(_picks).cast<String, String>()),
      OnlineRound.act => Map.of(_actGains),
      OnlineRound.mystery => {
        for (final e in _picks.entries)
          if (e.value == _case!.culprit) e.key: mysteryPoints,
      },
    };
    state = state.copyWith(
      phase: RoomPhase.reveal,
      players: [for (final p in state.players) p.withScore(p.score + (gains[p.id] ?? 0))],
      picks: Map.of(_picks),
      gains: gains,
    );
  }

  Map<String, int> _choiceGains() {
    final right = state.prompt!.answer;
    return {
      for (final e in _picks.entries)
        if (e.value == right) e.key: speedPoints(max(0, state.seconds - _answerMs[e.key]! ~/ 1000)),
    };
  }

  /// مين فينا؟: whoever voted with the majority wins. Nobody wins when no
  /// one got two votes.
  static Map<String, int> whoGains(Map<String, String> votes) {
    final counts = <String, int>{};
    for (final v in votes.values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    final top = counts.values.fold(0, max);
    if (top < 2) return {};
    final chosen = {
      for (final e in counts.entries)
        if (e.value == top) e.key,
    };
    return {
      for (final e in votes.entries)
        if (chosen.contains(e.value)) e.key: whoPoints,
    };
  }
}
