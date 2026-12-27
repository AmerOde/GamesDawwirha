import 'dart:math';

import 'package:flutter/widgets.dart' show StringCharacters;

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

  /// Questions in a row a phone may stay silent before the others stop
  /// waiting for it. A phone that is there but has no answer says so
  /// (`here`), so only a lost one ever gets this far.
  static const missesBeforeAway = 2;

  /// Trivia and proverbs: 100, plus 10 for every second left.
  static int speedPoints(int secondsLeft) => 100 + secondsLeft * 10;

  int _startedAt = 0;
  int? _pausedAt;
  final _picks = <String, Object>{};
  final _answerMs = <String, int>{};
  final _actGains = <String, int>{};
  List<String> _actors = [];
  CaseFile? _case;

  /// Questions in a row each phone let pass without a word.
  final _missed = <String, int>{};

  /// Players who walked out during the game: gone from the next one.
  final _left = <String>{};

  /// The case being played, for the culprit at the reveal.
  CaseFile? get currentCase => _case;

  bool get canStart => state.phase == RoomPhase.lobby && state.players.length >= minPlayers;

  // Lobby ------------------------------------------------------------------

  /// Adds a player, or updates one who joins again. Late joiners are refused
  /// once the game started, unless they were in it already. Their own phone
  /// tells them why: it sees the room full, or under way without them.
  bool join(String id, String name, String emoji) {
    final known = state.player(id);
    if (known != null) {
      _back(id);
      if (known.name != name || known.emoji != emoji) {
        state = state.copyWith(
          players: [for (final p in state.players) p.id == id ? RoomPlayer(id: id, name: name, emoji: emoji, color: p.color, score: p.score) : p],
        );
      }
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

  /// Leaves the lobby, or walks out of a running game: the score stays on
  /// the board, but nobody waits for them. The host never leaves.
  void leave(String id) {
    if (id == state.hostId || state.player(id) == null) return;
    if (state.phase == RoomPhase.lobby) {
      _missed.remove(id);
      state = state.copyWith(players: state.players.where((p) => p.id != id).toList(), away: state.away.where((x) => x != id).toList());
      return;
    }
    _left.add(id);
    _missed[id] = missesBeforeAway;
    if (!state.away.contains(id)) state = state.copyWith(away: [...state.away, id]);
    if (state.phase == RoomPhase.act && state.prompt?.actor == id) {
      _finishStep();
    } else {
      _finishIfAllIn();
    }
  }

  void start(List<OnlineRound> plan) {
    if (!canStart || plan.isEmpty) return;
    state = state.copyWith(plan: plan, round: 0);
    _intro();
  }

  /// The same friends, another game: back to the lobby with the scores at
  /// zero. New friends can join there, and whoever walked out is gone.
  void again() {
    if (state.phase != RoomPhase.finished) return;
    state = RoomState(
      code: state.code,
      hostId: state.hostId,
      players: [
        for (final p in state.players)
          if (!_left.contains(p.id)) p.withScore(0),
      ],
      plan: state.plan,
      away: state.away.where((id) => !_left.contains(id)).toList(),
      hostAway: state.hostAway,
      game: state.game + 1,
      version: state.version + 1,
    );
    _left.clear();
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
          _scores();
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
        // The host may cut a question or a turn short. Nobody missed it then:
        // they were not given their full time.
        _finishStep(cut: true);
      case RoomPhase.lobby:
      case RoomPhase.finished:
        break;
    }
  }

  void _scores() => state = state.copyWith(phase: RoomPhase.scores, clearPrompt: true, answered: [], picks: {}, gains: {});

  void _beginStep(int now) {
    _picks.clear();
    _answerMs.clear();
    _actGains.clear();
    _startedAt = _pausedAt ?? now;
    final r = state.currentRound!;
    final actor = r == OnlineRound.act ? _nextActor() : null;
    if (r == OnlineRound.act && actor == null) {
      // Everyone left to act has gone: the round is over.
      _scores();
      return;
    }
    final (prompt, seconds) = switch (r) {
      OnlineRound.trivia => (_triviaPrompt(), triviaSeconds),
      OnlineRound.proverb => (_proverbPrompt(), proverbSeconds),
      OnlineRound.who => (Prompt(kind: 'vote', text: content.who.draw().text), whoSeconds),
      OnlineRound.act => (_actPrompt(actor!), actSeconds),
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

  /// Whose turn it is to act: the next in line who is still here.
  String? _nextActor() {
    for (var i = state.step; i < _actors.length; i++) {
      if (state.away.contains(_actors[i])) continue;
      _actors.insert(state.step, _actors.removeAt(i));
      return _actors[state.step];
    }
    return null;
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

  // The host's phone ---------------------------------------------------------

  /// The host can't run the game for a moment (left the app, lost the
  /// connection): the clock stops for everyone. In the lobby and at the end
  /// there is no clock.
  void pause(int now) {
    if (_pausedAt != null || state.phase == RoomPhase.lobby || state.phase == RoomPhase.finished) return;
    _pausedAt = now;
    state = state.copyWith(hostAway: true);
  }

  /// The host is back: the clock goes on from where it stopped.
  void resume(int now) {
    final at = _pausedAt;
    if (at == null) return;
    _startedAt += now - at;
    _pausedAt = null;
    state = state.copyWith(hostAway: false);
  }

  /// Milliseconds left for the question or turn, or null outside one.
  int? left(int now) => switch (state.phase) {
    RoomPhase.question || RoomPhase.act => max(0, state.seconds * 1000 - ((_pausedAt ?? now) - _startedAt)),
    _ => null,
  };

  // Messages ---------------------------------------------------------------

  /// A message from a phone: join, leave, an answer, the actor's call, or
  /// `here` (still with you, no answer). Phones are not trusted: anything
  /// that is not exactly what the moment allows is dropped.
  void receive(String from, Map<String, dynamic> msg, int now) {
    final type = msg['type'];
    if (type == 'join') {
      join(from, cleanName(msg['name']), cleanEmoji(msg['emoji']));
      return;
    }
    if (state.player(from) == null) return;
    if (type == 'leave') {
      leave(from);
      return;
    }
    _back(from);
    if (type == 'answer') _answer(from, msg['step'], msg['value'], now);
    if (type == 'act') _act(from, msg['step'], msg['value'], msg['got']);
  }

  /// [id] gave a sign of life: the others wait for them again.
  void _back(String id) {
    _missed.remove(id);
    _left.remove(id);
    if (state.away.contains(id)) state = state.copyWith(away: state.away.where((x) => x != id).toList());
  }

  void _answer(String from, Object? step, Object? raw, int now) {
    if (state.phase != RoomPhase.question || step != state.stepKey || _picks.containsKey(from)) return;
    final value = _pick(raw);
    if (value == null) return;
    _picks[from] = value;
    _answerMs[from] = (_pausedAt ?? now) - _startedAt;
    state = state.copyWith(answered: [...state.answered, from]);
    _finishIfAllIn();
  }

  /// [raw] as an answer this question takes (an option, a player or a
  /// suspect), or null.
  Object? _pick(Object? raw) {
    final p = state.prompt!;
    return switch (p.kind) {
      'choice' => raw is num && raw == raw.truncate() && raw >= 0 && raw < p.options.length ? raw.toInt() : null,
      'vote' => raw is String && state.player(raw) != null ? raw : null,
      _ => raw is String && _case!.suspects.any((s) => s.id == raw) ? raw : null,
    };
  }

  /// Ends the question early once everyone who is still here has answered.
  void _finishIfAllIn() {
    if (state.phase != RoomPhase.question || _picks.isEmpty) return;
    if (state.players.every((p) => _picks.containsKey(p.id) || state.away.contains(p.id))) _finishStep();
  }

  /// The actor's phone: [got] is who guessed [word], or null to skip it. The
  /// word is named so that a second tap doesn't count for the next one.
  void _act(String from, Object? step, Object? word, Object? got) {
    final p = state.prompt;
    if (state.phase != RoomPhase.act || step != state.stepKey || p == null || from != p.actor || word != p.word) return;
    final winner = got is String && got != from ? state.player(got) : null;
    // Only a plain skip, or a player who is really in the room, moves on.
    if (got != null && winner == null) return;
    var guessed = p.guessed;
    if (winner != null) {
      _actGains[winner.id] = (_actGains[winner.id] ?? 0) + actPoints;
      _actGains[from] = (_actGains[from] ?? 0) + actPoints;
      guessed = [...guessed, '${p.word} (${winner.name})'];
    }
    state = state.copyWith(prompt: _actPrompt(from, guessed), gains: Map.of(_actGains));
  }

  /// Ends the question when its time is up.
  void tick(int now) {
    if (_pausedAt != null) return;
    if ((state.phase == RoomPhase.question || state.phase == RoomPhase.act) && now - _startedAt >= state.seconds * 1000) {
      _finishStep();
    }
  }

  // Scoring ----------------------------------------------------------------

  void _finishStep({bool cut = false}) {
    final gains = switch (state.currentRound!) {
      OnlineRound.trivia || OnlineRound.proverb => _choiceGains(),
      OnlineRound.who => whoGains({for (final e in _picks.entries) e.key: '${e.value}'}),
      OnlineRound.act => Map.of(_actGains),
      OnlineRound.mystery => {
        for (final e in _picks.entries)
          if (e.value == _case!.culprit) e.key: mysteryPoints,
      },
    };
    if (state.phase == RoomPhase.question && !cut) {
      for (final p in state.players) {
        if (!_picks.containsKey(p.id)) _missed[p.id] = (_missed[p.id] ?? 0) + 1;
      }
    }
    state = state.copyWith(
      phase: RoomPhase.reveal,
      players: [for (final p in state.players) p.withScore(p.score + (gains[p.id] ?? 0))],
      picks: Map.of(_picks),
      gains: gains,
      away: [
        for (final p in state.players)
          if ((_missed[p.id] ?? 0) >= missesBeforeAway) p.id,
      ],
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

/// The longest name a player can have, here and in the one-phone game.
const maxNameLength = 14;

// Line breaks, control marks, and the invisible marks that flip or hide text.
// The joiners (200C, 200D) stay: Arabic and some emojis need them.
final _hidden = RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B\u200E\u200F\u2028-\u202E\u2060-\u206F\uFEFF]');

/// A name from another phone, as everyone will see it: one short line.
String cleanName(Object? raw) {
  if (raw is! String) return 'ضيف';
  final flat = (raw.length > 200 ? raw.substring(0, 200) : raw).replaceAll(_hidden, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final out = StringBuffer();
  for (final c in flat.characters.take(maxNameLength)) {
    // One letter can carry endless marks: stop before they pile up.
    if (out.length + c.length > maxNameLength * 2) break;
    out.write(c);
  }
  final name = out.toString().trim();
  return name.isEmpty ? 'ضيف' : name;
}

/// A picture from another phone: one emoji, never words.
String cleanEmoji(Object? raw) {
  final ok = raw is String && raw.isNotEmpty && raw.length <= 12 && raw.characters.length == 1 && !RegExp(r'[\p{L}\p{N}\p{P}\s]', unicode: true).hasMatch(raw);
  return ok ? raw : playerEmojis.first;
}
