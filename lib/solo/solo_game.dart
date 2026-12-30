import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/content_file.dart';
import '../content/packs.dart';
import '../content/question_bank.dart';
import '../content/seen_store.dart';
import '../core/numbers.dart';
import '../core/remote.dart';
import '../core/remote_control.dart';
import '../core/telemetry.dart';
import '../game/models.dart';
import '../game/plan.dart';
import 'rival.dart';
import 'solo_record.dart';

/// The two at the table.
enum Side {
  me,
  him;

  Side get other => this == me ? him : me;
}

/// What is played against سلّوم. All of it is for one player: nobody has to
/// shout, to judge or to look away.
enum SoloRound implements Switchable {
  /// The same question for both, and whoever is quicker gets more.
  quiz('تحدي المعلومات', '🧠', ContentKind.trivia, SoloNumbers.quizSteps, 'round_trivia'),

  /// He talks around a word, and what the player does not get goes to him.
  riddle('وش قصدي؟', '💬', ContentKind.riddles, SoloNumbers.riddleSteps, 'solo_riddle'),

  /// The end of a proverb out of its words.
  proverb('كمّل المثل', '📜', ContentKind.proverbs, SoloNumbers.proverbSteps, 'round_proverb'),

  /// Each guesses what the other one takes.
  mind('أقرا أفكارك', '🔮', ContentKind.pairs, SoloNumbers.mindSteps, 'solo_mind'),
  dialect('تحدي اللهجات', '🗣️', ContentKind.dialects, SoloNumbers.dialectSteps, 'round_dialect'),

  /// The quicker finger, the ring under the cups, five seconds in the head,
  /// and the bomb.
  finger('حطّ إصبعك', '✋', null, SoloNumbers.fingerSteps, 'round_fingers');

  const SoloRound(this.label, this.emoji, this.deals, this.steps, this.switchName);
  final String label, emoji;

  /// What it needs from the question bank; null for nothing.
  final ContentKind? deals;
  final int steps;

  @override
  final String switchName;

  /// Those that can be had now. One that [remote] switched off is out, unless
  /// that would leave nothing to play. And the [theme], the card of the picked
  /// pack, brings its own, as it does for a group (`GameSettings.roundsFor`).
  static List<SoloRound> offered(Remote remote, {ContentPack? theme}) {
    final on = values.where(remote.isOn).toList(), able = on.isEmpty ? values : on;
    if (theme == null) return able;
    final own = able.where((r) => r.deals == null || theme.has.contains(r.deals!.file)).toList();
    return own.length < SoloNumbers.leastKinds ? able : own;
  }
}

/// How long an evening against him is.
enum SoloLength {
  short(SoloNumbers.shortRounds, 'سريعة'),
  normal(SoloNumbers.normalRounds, 'عادية'),
  long(SoloNumbers.longRounds, 'طويلة');

  const SoloLength(this.rounds, this.label);
  final int rounds;
  final String label;
}

/// Where the evening is. After every round comes the [board], after every
/// second one the wheel of [luck], and before the last one the [stakes].
enum SoloPhase { intro, playing, board, luck, stakes, finished }

/// What is on the wheel of luck, for whoever is behind.
enum Luck {
  plus100('+100', '🪙'),
  steal('اسرق 150', '🦊'),
  plus200('+200', '💰'),
  nothing('ولا شي', '💨'),
  twice('دبل الجاية', '⚡'),
  plus150('+150', '🎁'),
  swap('بدّل النقاط', '🔄'),
  both('100 للاثنين', '🤝');

  const Luck(this.label, this.emoji);
  final String label, emoji;

  static const stolen = 150;
}

/// What something brought both: a round, a turn of the wheel, the stakes.
typedef SoloLine = ({String label, String emoji, int mine, int his});

@immutable
class SoloState {
  const SoloState({
    required this.me,
    required this.form,
    required this.plan,
    required this.pack,
    required this.seconds,
    this.index = 0,
    this.phase = SoloPhase.intro,
    this.mine = 0,
    this.his = 0,
    this.from = (mine: 0, his: 0),
    this.marks = const [],
    this.log = const [],
    this.boost,
    this.stakes = const {},
    this.spinner = Side.me,
    this.right = 0,
    this.streak = 0,
    this.bestStreak = 0,
  });

  final Player me;
  final RivalForm form;

  /// The kind of every round, decided at the start.
  final List<SoloRound> plan;
  final String pack;

  /// The time for a question.
  final int seconds;
  final int index;
  final SoloPhase phase;

  /// The points of both, and what they had when this round began.
  final int mine, his;
  final ({int mine, int his}) from;

  /// Who took each step of this round so far, null for nobody.
  final List<Side?> marks;

  /// What brought points until now, a line each.
  final List<SoloLine> log;

  /// Whose points count twice in this round, or in the next one, from the wheel.
  final Side? boost;

  /// What each put on winning the last round.
  final Map<Side, int> stakes;

  /// Who turns the wheel.
  final Side spinner;

  /// Of the player: the steps that went right, how many in a row now and at
  /// the most.
  final int right, streak, bestStreak;

  SoloRound get round => plan[index];
  bool get isLast => index == plan.length - 1;
  int get lead => mine - his;
  int scoreOf(Side side) => side == Side.me ? mine : his;

  /// What both got in this round until now.
  ({int mine, int his}) get gained => (mine: mine - from.mine, his: his - from.his);

  /// How many times points count for [side] in this round.
  int timesFor(Side side) => (isLast ? SoloNumbers.lastRoundTimes : 1) * (boost == side ? 2 : 1);

  /// Who is behind: nobody when both have the same.
  Side? get behind => mine == his ? null : (mine < his ? Side.me : Side.him);

  SoloState copyWith({
    int? index,
    SoloPhase? phase,
    int? mine,
    int? his,
    ({int mine, int his})? from,
    List<Side?>? marks,
    List<SoloLine>? log,
    Object? boost = _keep,
    Map<Side, int>? stakes,
    Side? spinner,
    int? right,
    int? streak,
    int? bestStreak,
  }) => SoloState(
    me: me,
    form: form,
    plan: plan,
    pack: pack,
    seconds: seconds,
    index: index ?? this.index,
    phase: phase ?? this.phase,
    mine: mine ?? this.mine,
    his: his ?? this.his,
    from: from ?? this.from,
    marks: marks ?? this.marks,
    log: log ?? this.log,
    boost: identical(boost, _keep) ? this.boost : boost as Side?,
    stakes: stakes ?? this.stakes,
    spinner: spinner ?? this.spinner,
    right: right ?? this.right,
    streak: streak ?? this.streak,
    bestStreak: bestStreak ?? this.bestStreak,
  );

  static const _keep = Object();
}

/// An evening for one player against سلّوم: plans the rounds, deals what is in
/// them, keeps both scores. What he does in a round comes from his [mind]; the
/// rounds' own screens (views/) ask for it.
class SoloController extends Notifier<SoloState?> {
  SoloController({Random? random}) : _rnd = random ?? Random();

  final Random _rnd;
  late QuestionBank _bank;
  Map<ContentKind, QuestionDeck> _decks = const {};
  late RivalMind mind;
  Stopwatch _played = clock.stopwatch();

  @override
  SoloState? build() => null;

  /// [seen] remembers played content across evenings, so fresh items come first.
  void start({
    required Player me,
    required RivalForm form,
    required SoloLength length,
    required QuestionBank bank,
    String pack = ContentPack.baseId,
    Set<SoloRound> off = const {},
    SeenStore? seen,
  }) {
    final remote = ref.read(remoteProvider);
    _bank = bank;
    _decks = {for (final kind in ContentKind.solo) kind: kind.deckFrom(bank, pack: pack, rnd: _rnd, seen: seen)};
    mind = RivalMind(form, _rnd);
    state = SoloState(
      me: me,
      form: form,
      plan: Plan.rounds(length.rounds, _rnd, roundsFor(bank, pack, remote, off: off)),
      pack: pack,
      seconds: remote[Dial.triviaSeconds],
    );
    _played = clock.stopwatch()..start();
    Telemetry.event('solo_start', {'form': form.name, 'pack': pack, 'rounds': length.rounds});
  }

  /// What an evening with [pack] is made of, without what is [off]. A pack
  /// brings its own rounds: one that has nothing of it is left out, as long as
  /// enough others are there. Never empty.
  static List<SoloRound> roundsFor(QuestionBank bank, String pack, Remote remote, {Set<SoloRound> off = const {}}) {
    bool has(SoloRound r, bool Function(ContentItem) which) => r.deals == null || bank.of(r.deals!).any(which);
    final all = SoloRound.offered(remote).where((r) => has(r, (_) => true)).toList();
    final own = all.where((r) => has(r, (q) => q.pack == pack)).toList();
    final offered = own.length >= SoloNumbers.leastKinds ? own : all;
    final picked = offered.where((r) => !off.contains(r)).toList();
    return picked.isEmpty ? offered : picked;
  }

  // Dealing -------------------------------------------------------------

  QuestionDeck<T> _deck<T extends ContentItem>(ContentKind<T> kind) => _decks[kind]! as QuestionDeck<T>;

  /// Two questions to pick one of: about different things where it can be, and
  /// one of them harder and worth more. The [golden] ones are the hardest there
  /// are. [take] the picked one.
  (TriviaItem, TriviaItem) offers({bool golden = false}) {
    final from = _deck(ContentKind.trivia).next(2)..shuffle(_rnd), s = state!;
    final level = golden ? 3 : Plan.level(s.index, s.plan.length);
    final a = from.firstWhere((q) => q.level == level, orElse: () => from.first);
    int suits(TriviaItem q) => (q.category == a.category ? 0 : 2) + (golden ? (q.level == 3 ? 4 : 0) : (q.level == a.level ? 0 : 1));
    var b = from.firstWhere((q) => q != a, orElse: () => a);
    for (final q in from) {
      if (q != a && suits(q) > suits(b)) b = q;
    }
    return _rnd.nextBool() ? (a, b) : (b, a);
  }

  TriviaItem take(TriviaItem question) => _deck(ContentKind.trivia).take(question);

  List<TriviaItem> drawDialects() => _deck(ContentKind.dialects).drawMany(SoloRound.dialect.steps);
  List<RiddleItem> drawRiddles() => _deck(ContentKind.riddles).drawMany(SoloRound.riddle.steps);
  List<PairItem> drawPairs() => _deck(ContentKind.pairs).drawMany(SoloRound.mind.steps);

  /// Those that end in more than one word first: one word is no puzzle.
  List<ProverbItem> drawProverbs() => [for (var i = 0; i < SoloRound.proverb.steps; i++) _deck(ContentKind.proverbs).draw(prefer: (p) => p.end.contains(' '))];

  /// Words from the ends of other proverbs, to put among those of [item]: from
  /// its own kind first.
  List<String> strayWords(ProverbItem item, int count) {
    final own = item.end.split(' ').map(plain).toSet(), taken = <String>{};
    return [
      for (final same in const [true, false])
        for (final p in [..._bank.of(ContentKind.proverbs)]..shuffle(_rnd))
          if ((p.region == item.region) == same)
            for (final w in p.end.split(' '))
              if (w.length > 2 && !own.contains(plain(w)) && taken.add(plain(w))) w,
    ].take(count).toList();
  }

  /// The end of another proverb, for سلّوم to finish [item] with: one of its own
  /// kind, if there is any. Never one of [these]: some of them are still to
  /// come, and he would give the end away.
  String wrongEnd(ProverbItem item, List<ProverbItem> these) {
    final others = [
      for (final p in _bank.of(ContentKind.proverbs))
        if (!these.contains(p) && p.end.contains(' ')) p,
    ];
    final alike = [
      for (final p in others)
        if (p.region == item.region) p,
    ];
    final from = alike.isEmpty ? others : alike;
    return (from.isEmpty ? item : from[_rnd.nextInt(from.length)]).end;
  }

  // Flow ----------------------------------------------------------------

  void beginRound() {
    final s = state!;
    Telemetry.event('round_start', {'round': 'solo_${s.round.name}', 'number': s.index + 1});
    state = s.copyWith(phase: SoloPhase.playing);
  }

  /// A step of the round is over, with so much for each before it is counted
  /// twice or not. Returns what they got.
  ({int mine, int his}) score({int mine = 0, int his = 0, bool? right}) {
    final s = state!, got = (mine: mine * s.timesFor(Side.me), his: his * s.timesFor(Side.him));
    final went = right ?? mine > 0, streak = went ? s.streak + 1 : 0;
    state = s.copyWith(
      mine: s.mine + got.mine,
      his: s.his + got.his,
      marks: [...s.marks, mine == his ? null : (mine > his ? Side.me : Side.him)],
      right: s.right + (went ? 1 : 0),
      streak: streak,
      bestStreak: max(s.bestStreak, streak),
    );
    return got;
  }

  void finishRound() {
    final s = state!, g = s.gained;
    state = s.copyWith(phase: SoloPhase.board, boost: null, log: [...s.log, (label: s.round.label, emoji: s.round.emoji, mine: g.mine, his: g.his)]);
  }

  /// On from the board: the wheel if it is due, the next round, or the end.
  void afterBoard() {
    final s = state!;
    if (s.isLast) return _finish();
    if (Plan.wheelDue(s.index, s.plan.length)) {
      state = s.copyWith(phase: SoloPhase.luck, spinner: s.behind ?? Side.me);
    } else {
      _nextRound();
    }
  }

  Luck spin() => Luck.values[_rnd.nextInt(Luck.values.length)];

  /// What the wheel brought whoever turned it.
  void settle(Luck luck) {
    final s = state!, side = s.spinner, own = s.scoreOf(side), other = s.scoreOf(side.other), stolen = min(Luck.stolen, other);
    final (int forOwn, int forOther) = switch (luck) {
      Luck.plus100 => (100, 0),
      Luck.plus150 => (150, 0),
      Luck.plus200 => (200, 0),
      Luck.both => (100, 100),
      Luck.steal => (stolen, -stolen),
      Luck.swap => (other - own, own - other),
      Luck.twice || Luck.nothing => (0, 0),
    };
    final (mine, his) = side == Side.me ? (forOwn, forOther) : (forOther, forOwn);
    state = s.copyWith(
      mine: s.mine + mine,
      his: s.his + his,
      log: [...s.log, (label: 'عجلة الحظ: ${luck.label}', emoji: luck.emoji, mine: mine, his: his)],
      boost: luck == Luck.twice ? side : null,
    );
  }

  void afterLuck() => _nextRound();

  void _nextRound() {
    final s = state!, i = s.index + 1;
    state = s.copyWith(index: i, from: (mine: s.mine, his: s.his), marks: const [], phase: i == s.plan.length - 1 ? SoloPhase.stakes : SoloPhase.intro);
  }

  /// The player puts [mine] on winning the last round. What he puts on it he
  /// shows only afterwards.
  void stake(int mine) {
    final s = state!;
    state = s.copyWith(
      stakes: {
        Side.me: mine,
        Side.him: mind.stakeOf(s.his, lead: s.lead),
      },
      phase: SoloPhase.intro,
    );
  }

  /// What the stakes come to when the last round is over: whoever won it gets
  /// what they put on it, whoever lost it loses that.
  ({int mine, int his}) get stakesPay {
    final s = state!, g = s.gained;
    return (mine: (s.stakes[Side.me] ?? 0) * (g.mine - g.his).sign, his: (s.stakes[Side.him] ?? 0) * (g.his - g.mine).sign);
  }

  void payStakes() {
    final s = state!, pay = stakesPay;
    state = s.copyWith(
      mine: s.mine + pay.mine,
      his: s.his + pay.his,
      stakes: const {},
      log: [...s.log, (label: 'الرهان', emoji: '🎯', mine: pay.mine, his: pay.his)],
    );
  }

  void _finish() {
    final s = state!;
    ref.read(soloRecordProvider.notifier).update((r) => r.finished(s.form, mine: s.mine, his: s.his));
    state = s.copyWith(phase: SoloPhase.finished);
    Telemetry.event('solo_finish', {'form': s.form.name, 'rounds': s.plan.length, 'won': s.lead > 0 ? 1 : 0, 'minutes': _played.elapsed.inMinutes});
  }

  /// Leaves the evening, finished or not.
  void quit() {
    final s = state;
    if (s != null && s.phase != SoloPhase.finished) {
      Telemetry.event('solo_quit', {'round': s.round.name, 'number': s.index + 1, 'at': s.phase.name, 'minutes': _played.elapsed.inMinutes});
    }
    state = null;
  }
}

final soloProvider = NotifierProvider<SoloController, SoloState?>(SoloController.new);
