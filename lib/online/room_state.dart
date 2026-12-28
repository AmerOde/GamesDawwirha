import 'package:flutter/foundation.dart';

import '../core/numbers.dart';
import '../core/remote.dart';
import '../game/models.dart' show RoundType;
import '../harbouq/harbouq_game.dart' show HarbouqGame;

/// 🌐 Online rooms: everyone plays from their own phone, talking over their
/// own WhatsApp call. One phone (the host's) runs the game and publishes a
/// [RoomState]; the others only read it and send messages back.
///
/// Everything here is plain JSON, so the same state lives in memory (tests and
/// dev builds) or in a Firestore document.

/// Why this phone can't show a room: one side has to update its app, or the
/// state makes no sense.
enum RoomTrouble { newerHost, olderHost, garbled }

/// A room this phone can't show.
class RoomUnreadable implements Exception {
  const RoomUnreadable(this.why);
  final RoomTrouble why;

  @override
  String toString() => 'RoomUnreadable: ${why.name}';
}

/// Numbers come back as doubles from some platforms (the web, for one).
int _int(Object? v, [int or = 0]) => v is num ? v.toInt() : or;
Object? _noDouble(Object? v) => v is num ? v.toInt() : v;

/// The rounds that work at a distance. حطّ إصبعك needs one shared screen.
enum OnlineRound implements Switchable {
  trivia('تحدي المعلومات', '🧠', 'سؤال يطلع للكل بنفس اللحظة. جاوب صح وبسرعة… كل ثانية تفرق!'),
  who('مين فينا؟', '🤭', 'كل واحد يصوّت سرّاً. اللي صوّتوا مع الأغلبية ياخذون نقاط.'),
  proverb('كمّل المثل', '📜', 'سلّوم يقول أول المثل، وأنت اختار آخره. الأسرع ياخذ أكثر.'),
  act('مثّلها', '🎭', 'واحد يمثّل الكلمة قدام الكاميرا بالمكالمة، والباقين يصيحون! هو يختار مين عرفها.'),
  mystery('قضية سلّوم', '🕵️', 'كل واحد يقرأ الأدلة على جواله ويتّهم سرّاً. اللي يكشف الكذّاب ياخذ ${OnlineNumbers.mysteryPoints}.');

  const OnlineRound(this.label, this.emoji, this.rule);
  final String label;
  final String emoji;
  final String rule;

  /// The kind of [Prompt] it asks.
  String get kind => switch (this) {
    trivia || proverb => 'choice',
    who => 'vote',
    act => 'act',
    mystery => 'mystery',
  };

  String get title => '$emoji $label';

  /// The same switch as the round, or the game, that it is on one phone.
  @override
  String get switchName => switch (this) {
    trivia => RoundType.trivia,
    who => RoundType.whoAmongUs,
    proverb => RoundType.proverb,
    act => RoundType.actIt,
    mystery => HarbouqGame.mystery as Switchable,
  }.switchName;

  /// What a host can pick from now. Something always stays.
  static List<OnlineRound> offered(Remote remote) {
    final on = values.where(remote.isOn).toList();
    return on.isEmpty ? values : on;
  }
}

enum RoomPhase { lobby, intro, question, reveal, act, scores, finished }

@immutable
class RoomPlayer {
  const RoomPlayer({required this.id, required this.name, required this.emoji, this.color = 0, this.score = 0});

  factory RoomPlayer.fromJson(Map<String, dynamic> j) =>
      RoomPlayer(id: j['id'] as String, name: j['name'] as String, emoji: j['emoji'] as String, color: _int(j['color']), score: _int(j['score']));

  final String id;
  final String name;
  final String emoji;

  /// Index into playerColors.
  final int color;
  final int score;

  RoomPlayer withScore(int s) => RoomPlayer(id: id, name: name, emoji: emoji, color: color, score: s);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'emoji': emoji, 'color': color, 'score': score};
}

/// What is on everyone's screen right now. Its shape depends on the round:
/// - choice (trivia, proverb): text, options, answer
/// - vote (who): text
/// - act: actor, word, category, guessed (names of who got each word)
/// - mystery: caseId
@immutable
class Prompt {
  const Prompt({
    required this.kind,
    this.text = '',
    this.label = '',
    this.options = const [],
    this.answer = -1,
    this.actor,
    this.word = '',
    this.caseId = '',
    this.guessed = const [],
  });

  factory Prompt.fromJson(Map<String, dynamic> j) => Prompt(
    kind: j['kind'] as String,
    text: j['text'] as String? ?? '',
    label: j['label'] as String? ?? '',
    options: (j['options'] as List?)?.cast<String>() ?? const [],
    answer: _int(j['answer'], -1),
    actor: j['actor'] as String?,
    word: j['word'] as String? ?? '',
    caseId: j['caseId'] as String? ?? '',
    guessed: (j['guessed'] as List?)?.cast<String>() ?? const [],
  );

  final String kind;
  final String text;

  /// A small label over the question: its category or region.
  final String label;
  final List<String> options;

  /// The right option's index. It is only sent to the phones at the reveal;
  /// before that they get -1.
  final int answer;

  /// مثّلها: who is acting, the word only they see, and the words guessed.
  final String? actor;
  final String word;
  final List<String> guessed;

  final String caseId;

  Map<String, dynamic> toJson({bool hideAnswer = false}) => {
    'kind': kind,
    if (text.isNotEmpty) 'text': text,
    if (label.isNotEmpty) 'label': label,
    if (options.isNotEmpty) 'options': options,
    if (answer >= 0 && !hideAnswer) 'answer': answer,
    'actor': ?actor,
    if (word.isNotEmpty) 'word': word,
    if (caseId.isNotEmpty) 'caseId': caseId,
    if (guessed.isNotEmpty) 'guessed': guessed,
  };
}

@immutable
class RoomState {
  const RoomState({
    required this.code,
    required this.hostId,
    this.phase = RoomPhase.lobby,
    this.players = const [],
    this.plan = const [],
    this.round = 0,
    this.step = 0,
    this.steps = 0,
    this.prompt,
    this.seconds = 0,
    this.answered = const [],
    this.picks = const {},
    this.gains = const {},
    this.away = const [],
    this.hostAway = false,
    this.game = 0,
    this.version = 0,
    this.left,
  });

  /// Reads a room as the host published it. Throws [RoomUnreadable], never
  /// anything else, when this app can't make sense of it.
  factory RoomState.fromJson(Map<String, dynamic> j) {
    final proto = _int(j['proto'], 1);
    if (proto > protocol) throw const RoomUnreadable(RoomTrouble.newerHost);
    if (proto < oldest) throw const RoomUnreadable(RoomTrouble.olderHost);
    final RoomState s;
    try {
      s = RoomState(
        code: j['code'] as String,
        hostId: j['hostId'] as String,
        phase: RoomPhase.values.byName(j['phase'] as String),
        players: [for (final p in (j['players'] as List? ?? const [])) RoomPlayer.fromJson((p as Map).cast())],
        plan: [for (final r in (j['plan'] as List? ?? const [])) OnlineRound.values.byName(r as String)],
        round: _int(j['round']),
        step: _int(j['step']),
        steps: _int(j['steps']),
        prompt: j['prompt'] == null ? null : Prompt.fromJson((j['prompt'] as Map).cast()),
        seconds: _int(j['seconds']),
        answered: [...(j['answered'] as List? ?? const []).cast<String>()],
        picks: {for (final e in (j['picks'] as Map? ?? const {}).entries) e.key as String: _noDouble(e.value)},
        gains: {for (final e in (j['gains'] as Map? ?? const {}).entries) e.key as String: _int(e.value)},
        away: [...(j['away'] as List? ?? const []).cast<String>()],
        hostAway: j['hostAway'] == true,
        game: _int(j['game']),
        version: _int(j['version']),
        left: j['left'] is num ? _int(j['left']) : null,
      );
    } catch (_) {
      throw const RoomUnreadable(RoomTrouble.garbled);
    }
    if (!s._whole) throw const RoomUnreadable(RoomTrouble.garbled);
    return s;
  }

  /// Whether everything the screens will reach for is there. Another phone
  /// wrote this state, so nothing in it goes without saying.
  bool get _whole {
    if (player(hostId) == null) return false;
    if (phase == RoomPhase.lobby || phase == RoomPhase.finished) return true;
    final r = currentRound, p = prompt;
    if (r == null || step < 0 || step >= steps) return false;
    if (phase == RoomPhase.intro || phase == RoomPhase.scores) return true;
    if (p == null || p.kind != r.kind || (phase == RoomPhase.act) != (phase != RoomPhase.reveal && p.kind == 'act')) return false;
    bool option(Object? v) => v is int && v >= 0 && v < p.options.length;
    return switch (p.kind) {
      'choice' => p.options.length >= 2 && (phase != RoomPhase.reveal || option(p.answer)) && picks.values.every(option),
      'act' => player(p.actor ?? '') != null,
      _ => picks.values.every((v) => v is String),
    };
  }

  /// Goes up when an older app could no longer follow a room: a new round
  /// type, or a field whose meaning changed. New optional fields don't count.
  /// An app that meets a higher number asks its player to update.
  static const protocol = 2;

  /// The oldest host this app can still follow.
  static const oldest = 2;

  final String code;
  final String hostId;
  final RoomPhase phase;
  final List<RoomPlayer> players;
  final List<OnlineRound> plan;

  /// Index into [plan], and the question within the round.
  final int round;
  final int step;
  final int steps;
  final Prompt? prompt;

  /// The answer time for the current question or turn.
  final int seconds;

  /// Who has answered so far: only who, never what, until the reveal.
  final List<String> answered;

  /// At the reveal: what each player picked (an option index or a player id).
  final Map<String, dynamic> picks;

  /// Points won in the last question or turn, by player id.
  final Map<String, int> gains;

  /// Players nobody waits for: they left, or their phone went quiet for
  /// [OnlineNumbers.missesBeforeAway] questions. They are back with their next
  /// message.
  final List<String> away;

  /// The host's phone is out of the game for a moment: the clock stands still.
  final bool hostAway;

  /// Which game this is in the same room («لعبة ثانية» starts the next).
  final int game;

  /// Goes up with every change, so a phone knows a new question started.
  final int version;

  /// Milliseconds left for the question or turn when the host sent this, so
  /// every phone can set its countdown by the host's. Not on the host's own.
  final int? left;

  OnlineRound? get currentRound => round >= 0 && round < plan.length ? plan[round] : null;

  /// Names this exact question, so a late answer to an old one is ignored.
  String get stepKey => '$game.$round.$step';

  /// The players the others wait for.
  int get activeCount => players.where((p) => !away.contains(p.id)).length;

  /// Whether the only news since [before] is who has answered: nothing the
  /// phones need at once. Unchanged parts keep their identity in [copyWith].
  bool onlyAnsweredSince(RoomState before) =>
      phase == before.phase &&
      stepKey == before.stepKey &&
      hostAway == before.hostAway &&
      identical(players, before.players) &&
      identical(plan, before.plan) &&
      identical(prompt, before.prompt) &&
      identical(picks, before.picks) &&
      identical(gains, before.gains) &&
      identical(away, before.away) &&
      !identical(answered, before.answered);

  RoomPlayer? player(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<RoomPlayer> get standings => [...players]..sort((a, b) => b.score.compareTo(a.score));

  RoomState copyWith({
    RoomPhase? phase,
    List<RoomPlayer>? players,
    List<OnlineRound>? plan,
    int? round,
    int? step,
    int? steps,
    Prompt? prompt,
    bool clearPrompt = false,
    int? seconds,
    List<String>? answered,
    Map<String, dynamic>? picks,
    Map<String, int>? gains,
    List<String>? away,
    bool? hostAway,
  }) => RoomState(
    code: code,
    hostId: hostId,
    phase: phase ?? this.phase,
    players: players ?? this.players,
    plan: plan ?? this.plan,
    round: round ?? this.round,
    step: step ?? this.step,
    steps: steps ?? this.steps,
    prompt: clearPrompt ? null : (prompt ?? this.prompt),
    seconds: seconds ?? this.seconds,
    answered: answered ?? this.answered,
    picks: picks ?? this.picks,
    gains: gains ?? this.gains,
    away: away ?? this.away,
    hostAway: hostAway ?? this.hostAway,
    game: game,
    version: version + 1,
  );

  /// [left]: what the host's clock says, see [RoomState.left].
  Map<String, dynamic> toJson({int? left}) => {
    'proto': protocol,
    'code': code,
    'hostId': hostId,
    'phase': phase.name,
    'players': [for (final p in players) p.toJson()],
    'plan': [for (final r in plan) r.name],
    'round': round,
    'step': step,
    'steps': steps,
    // The right answer stays on the host's phone while people still pick.
    if (prompt != null) 'prompt': prompt!.toJson(hideAnswer: phase == RoomPhase.question),
    'seconds': seconds,
    'answered': answered,
    'picks': picks,
    'gains': gains,
    if (away.isNotEmpty) 'away': away,
    if (hostAway) 'hostAway': true,
    if (game > 0) 'game': game,
    'version': version,
    'left': ?left,
  };
}
