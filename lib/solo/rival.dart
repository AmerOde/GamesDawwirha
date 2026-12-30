import 'dart:math';

import '../content/items.dart';
import '../core/numbers.dart';

/// سلّوم as somebody to beat: five of him, each better than the one before.
/// [SoloNumbers.winsToOpen] evenings won against one of them bring the next.
enum RivalForm {
  /// Knows little, and takes his time to say so.
  calm('الرايق', 'شارب قهوته، وعلى أقل من مهله', skill: .05, pace: .1, nerve: .4, ahead: .25, behind: .25, xp: 30),

  /// Answers before he has thought.
  keen('المتحمّس', 'يجاوب قبل لا يخلص السؤال', skill: .2, pace: .95, nerve: .1, ahead: 1, behind: 1, xp: 45),
  serious('الجدّي', 'الليلة ما فيها مزح', skill: .6, pace: .5, nerve: .7, ahead: .25, behind: .5, xp: 60),
  sharp('الكشخة', 'نظارة وثقة، وحافظ الأجوبة', skill: .85, pace: .75, nerve: .75, ahead: .1, behind: .5, xp: 80),
  legend('الأسطورة', 'محد غلبه لين اليوم', skill: 1.1, pace: 1, nerve: .97, ahead: 0, behind: .5, xp: 120);

  const RivalForm(
    this.title,
    this.about, {
    required this.skill,
    required this.pace,
    required this.nerve,
    required this.ahead,
    required this.behind,
    required this.xp,
  });

  /// «سلّوم الرايق»
  final String title, about;

  /// How much he knows, how quick he is and how well he keeps calm, 0 to 1.
  final double skill, pace, nerve;

  /// How much of what he has he puts on the last round, when he is ahead and
  /// when he is not.
  final double ahead, behind;

  /// What beating him is worth in عالم حربوق.
  final int xp;

  String get full => 'سلّوم $title';
  RivalForm? get next => index + 1 < values.length ? values[index + 1] : null;
}

/// How well سلّوم knows about something.
enum Grip { strong, usual, weak }

/// How سلّوم plays. All of it hangs on [rnd]: with the same one he plays the
/// same evening.
class RivalMind {
  RivalMind(this.form, this.rnd);
  final RivalForm form;
  final Random rnd;

  /// What he can talk about for hours, and what he should keep out of. About
  /// دين he is never made to look silly.
  static const tastes = {'deen': .26, 'food': .18, 'heritage': .15, 'dialect': .12, 'animals': .04, 'science': -.17, 'football': -.2};

  static Grip gripOn(String topic) => switch (tastes[topic] ?? 0) {
    >= .1 => Grip.strong,
    <= -.1 => Grip.weak,
    _ => Grip.usual,
  };

  /// How likely he is to know an answer of this [level], when the player is
  /// [lead] points ahead of him.
  double chance({required int level, required String topic, int lead = 0}) {
    final knows = const {1: .4, 2: .28, 3: .17}[level] ?? .28;
    return (knows + .55 * form.skill + (tastes[topic] ?? 0) + _pull(lead)).clamp(.08, .96);
  }

  /// Far ahead he gets careless, and behind he pulls himself together, so that
  /// nobody runs away with the evening. The better he is, the less of it.
  double _pull(int lead) => (lead / 1000 * .14).clamp(-.12, .12) * (1 - .7 * min(1, form.skill));

  /// Whether he will be right, and after how many of the [seconds] he says so.
  ({bool right, double after}) answer({required int level, required String topic, required int lead, required int seconds}) =>
      (right: rnd.nextDouble() < chance(level: level, topic: topic, lead: lead), after: _after(seconds));

  double _after(int seconds) => seconds * (.6 - .34 * form.pace + rnd.nextDouble() * .27);

  /// Which of two questions he takes: where he expects more from it.
  TriviaItem choose(TriviaItem a, TriviaItem b) {
    double worth(TriviaItem q) => chance(level: q.level, topic: q.category) * SoloNumbers.quizPoints[q.level - 1];
    return worth(a) >= worth(b) ? a : b;
  }

  /// The end of a proverb: whether he has it, and after how many [seconds].
  ({bool right, double after}) proverb({required int lead, required int seconds}) =>
      (right: rnd.nextDouble() < (.38 + .54 * form.skill + _pull(lead)).clamp(.1, .97), after: seconds * (.55 - .3 * form.pace + rnd.nextDouble() * .25));

  /// How many seconds he leaves the player for a clue before he gives the next
  /// one, and takes his share for it.
  int get patience => (26 - 12 * form.pace).round();

  /// How long his finger takes to come off, in milliseconds, or null when it
  /// came off before its time.
  int? reaction() => rnd.nextDouble() > .78 + .2 * form.nerve ? null : (455 - 175 * form.pace + (rnd.nextDouble() - .5) * 130).round();

  /// By how many milliseconds he misses when he stops a clock he can't see, to
  /// either side.
  int misses() => ((90 + 620 * (1 - form.nerve)) * (rnd.nextDouble() - .5) * 2).round();

  /// How many seconds he keeps his finger on the bomb.
  double holds() => 2.6 + rnd.nextDouble() * (2.6 + 4.6 * form.nerve);

  /// How often he moves the cups before he lets the player pick, and how long
  /// each time takes. [again] is how often it was played already.
  ({int moves, int ms}) shuffle({int again = 0}) => (moves: 5 + form.index + again * 2, ms: max(210, 520 - 62 * form.index - 60 * again));

  /// What he puts on the last round out of [score], with the player [lead]
  /// points ahead of him.
  int stakeOf(int score, {required int lead}) => roundTo10(score * (lead < 0 ? form.ahead : form.behind));

  /// Which of a pair he believes the player takes: 0 or 1. What he knows of
  /// the player ([traits], by how often they went for it) leads him, the more
  /// the better he is.
  int guess(PairItem pair, Map<String, int> traits) {
    double pull(PairSide side) => side.traits.fold(0.0, (sum, t) => sum + (traits[t] ?? 0));
    final a = pull(pair.sides[0]), b = pull(pair.sides[1]), all = a.abs() + b.abs();
    final sure = all == 0 ? 0.0 : (a - b) / (all + 2);
    return rnd.nextDouble() < .5 + sure * (.25 + .25 * form.skill) ? 0 : 1;
  }
}

/// [value] in whole tens, as all points are.
int roundTo10(num value) => (value / 10).round() * 10;
