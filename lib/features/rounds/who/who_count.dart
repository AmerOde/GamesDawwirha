import 'dart:math';

/// The order the votes come out of the box, as the ids of who got them: one
/// for everybody who got any, then a second one for whoever got two, and so
/// on. So until the last one anybody ahead can still be caught, and the last
/// one always goes to someone with the most votes.
List<int> countingOrder(Map<int, int> counts, Random random) => [
  for (var vote = 1; counts.values.any((n) => n >= vote); vote++)
    ...[
      for (final MapEntry(key: id, value: votes) in counts.entries)
        if (votes >= vote) id,
    ]..shuffle(random),
];

/// When everything happens while the votes are counted, in milliseconds from
/// the moment the box is told to open.
class CountPlan {
  const CountPlan(this.order, {this.quick = false, this.luck = 0});

  factory CountPlan.draw(Map<int, int> counts, Random random, {bool quick = false}) =>
      CountPlan(countingOrder(counts, random), quick: quick, luck: random.nextInt(1 << 20));

  final List<int> order;

  /// The searchlights take less time, once everybody has seen the show.
  final bool quick;

  /// For what looks by chance, but has to look the same in every frame.
  final int luck;

  /// The box comes down on the stage.
  static const down = 430;

  /// The searchlights go on, one after the other.
  static const search = 640, secondLight = 190;

  /// How long a vote is in the air.
  static const flight = 470;

  /// How many are counted in the open. The last one is the newspaper's.
  int get open => order.length - 1;

  /// The first vote flies out.
  int get counting => quick ? 1500 : 2500;
  int get _apart => (2700 / max(1, open)).clamp(300, 560).round();

  int out(int i) => counting + i * _apart;
  int hit(int i) => out(i) + flight;

  /// The last vote comes up, and hangs there.
  int get last => hit(open - 1) + 420;

  /// It spins away, to come back as a newspaper.
  int get spin => last + 1900;
  int get end => spin + 380;

  /// How many votes [id] has got at [t].
  int votes(int id, double t) {
    var n = 0;
    for (var i = 0; i < open && hit(i) <= t; i++) {
      if (order[i] == id) n++;
    }
    return n;
  }

  /// Who is ahead after vote [i], the latest to get one first.
  List<int> ahead(int i) {
    final t = hit(i).toDouble(), all = {for (final id in order) id: votes(id, t)}, top = all.values.reduce(max);
    return [
      for (final id in {for (var k = i; k >= 0; k--) order[k]})
        if (all[id] == top) id,
    ];
  }
}
