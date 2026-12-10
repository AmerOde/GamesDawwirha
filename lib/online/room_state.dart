import 'package:flutter/foundation.dart';

/// 🌐 Online rooms: everyone plays from their own phone, talking over their
/// own WhatsApp call. One phone (the host's) runs the game and publishes a
/// [RoomState]; the others only read it and send messages back.
///
/// Everything here is plain JSON, so the same state can live in memory (tests
/// and the prototype) or in a Firestore document later.

/// The rounds that work at a distance. حطّ إصبعك needs one shared screen.
enum OnlineRound {
  trivia('تحدي المعلومات', '🧠', 'سؤال يطلع للكل بنفس اللحظة. جاوب صح وبسرعة… كل ثانية تفرق!'),
  who('مين فينا؟', '🤭', 'كل واحد يصوّت سرّاً. اللي صوّتوا مع الأغلبية ياخذون نقاط.'),
  proverb('كمّل المثل', '📜', 'سلّوم يقول أول المثل، وأنت اختار آخره. الأسرع ياخذ أكثر.'),
  act('مثّلها', '🎭', 'واحد يمثّل الكلمة قدام الكاميرا بالمكالمة، والباقين يصيحون! هو يختار مين عرفها.'),
  mystery('قضية سلّوم', '🕵️', 'كل واحد يقرأ الأدلة على جواله ويتّهم سرّاً. اللي يكشف الكذّاب ياخذ 200.');

  const OnlineRound(this.label, this.emoji, this.rule);
  final String label;
  final String emoji;
  final String rule;

  String get title => '$emoji $label';
}

enum RoomPhase { lobby, intro, question, reveal, act, scores, finished }

@immutable
class RoomPlayer {
  const RoomPlayer({required this.id, required this.name, required this.emoji, this.color = 0, this.score = 0});

  factory RoomPlayer.fromJson(Map<String, dynamic> j) => RoomPlayer(
    id: j['id'] as String,
    name: j['name'] as String,
    emoji: j['emoji'] as String,
    color: j['color'] as int? ?? 0,
    score: j['score'] as int? ?? 0,
  );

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
    answer: j['answer'] as int? ?? -1,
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

  /// The right option's index. The screens only show it at the reveal.
  final int answer;

  /// مثّلها: who is acting, the word only they see, and the words guessed.
  final String? actor;
  final String word;
  final List<String> guessed;

  final String caseId;

  Prompt copyWith({String? word, String? label, List<String>? guessed}) => Prompt(
    kind: kind,
    text: text,
    label: label ?? this.label,
    options: options,
    answer: answer,
    actor: actor,
    word: word ?? this.word,
    caseId: caseId,
    guessed: guessed ?? this.guessed,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind,
    if (text.isNotEmpty) 'text': text,
    if (label.isNotEmpty) 'label': label,
    if (options.isNotEmpty) 'options': options,
    if (answer >= 0) 'answer': answer,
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
    this.version = 0,
  });

  factory RoomState.fromJson(Map<String, dynamic> j) => RoomState(
    code: j['code'] as String,
    hostId: j['hostId'] as String,
    phase: RoomPhase.values.byName(j['phase'] as String),
    players: [for (final p in (j['players'] as List? ?? const [])) RoomPlayer.fromJson((p as Map).cast())],
    plan: [for (final r in (j['plan'] as List? ?? const [])) OnlineRound.values.byName(r as String)],
    round: j['round'] as int? ?? 0,
    step: j['step'] as int? ?? 0,
    steps: j['steps'] as int? ?? 0,
    prompt: j['prompt'] == null ? null : Prompt.fromJson((j['prompt'] as Map).cast()),
    seconds: j['seconds'] as int? ?? 0,
    answered: (j['answered'] as List?)?.cast<String>() ?? const [],
    picks: (j['picks'] as Map?)?.cast<String, dynamic>() ?? const {},
    gains: (j['gains'] as Map?)?.cast<String, int>() ?? const {},
    version: j['version'] as int? ?? 0,
  );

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

  /// Goes up with every change, so a phone knows a new question started.
  final int version;

  OnlineRound? get currentRound => round < plan.length ? plan[round] : null;

  /// Names this exact question, so a late answer to an old one is ignored.
  String get stepKey => '$round.$step';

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
    version: version + 1,
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'hostId': hostId,
    'phase': phase.name,
    'players': [for (final p in players) p.toJson()],
    'plan': [for (final r in plan) r.name],
    'round': round,
    'step': step,
    'steps': steps,
    if (prompt != null) 'prompt': prompt!.toJson(),
    'seconds': seconds,
    'answered': answered,
    'picks': picks,
    'gains': gains,
    'version': version,
  };
}
