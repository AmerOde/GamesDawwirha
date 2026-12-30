import 'dart:math';
import 'dart:typed_data';

import '../games/threads.dart';
import '../scene/prop.dart';
import '../suspects.dart';

/// Makes cases with clues that leave only one way, and none that is not
/// needed. The same [Random] makes the same cases.
class ThreadsMaker {
  ThreadsMaker(this.rnd);
  final Random rnd;

  /// What people have with them, and nothing that stands for a place.
  static const _things = [
    Prop.lantern, Prop.oldKey, Prop.camera, Prop.suitcase, Prop.radio, Prop.drum, Prop.envelope, Prop.guitar, Prop.falcon, Prop.dallah, Prop.incense, //
    Prop.watermelon, Prop.balloon, Prop.topHat, Prop.cat, Prop.magnifier, Prop.gift, Prop.candle, Prop.mantelClock, Prop.tulip,
  ];

  /// [count] people; with [order], it also matters when they came.
  ThreadsPuzzle make({required String id, int count = 3, bool order = false, int mistakes = 2}) {
    // The best of some: as many kinds of clues as can be.
    ThreadsPuzzle? best;
    var most = -1.0;
    for (var i = 0; i < (order ? 5 : 9) || best == null; i++) {
      final p = _one(id, count, order, mistakes);
      if (p == null) continue;
      final kinds = {for (final c in p.clues) (c.runtimeType, c is IsClue && !c.yes, c is PairClue && !c.yes)}.length;
      final good = kinds * 2 - p.clues.length - p.clues.where((c) => c is IsClue && c.yes).length * 2.0;
      if (good > most || best == null) (best, most) = (p, good);
    }
    return best;
  }

  ThreadsPuzzle? _one(String id, int n, bool order, int mistakes) {
    final people = ([...Suspect.others]..shuffle(rnd)).take(n).toList();
    final spots = ([...Spot.values]..shuffle(rnd)).take(n).toList();
    final props = ([..._things.where((p) => spots.every((s) => s.sign != p))]..shuffle(rnd)).take(n).toList();
    List<int> mixed() => [for (var i = 0; i < n; i++) i]..shuffle(rnd);
    final truth = [mixed(), mixed(), if (order) mixed()];
    final pool = _pool(n, truth)..shuffle(rnd);

    // Every way it could be, and for each clue which of them go with it.
    final ways = _ways(n, order);
    final masks = <Clue, Uint32List>{};
    Uint32List maskOf(Clue c) => masks[c] ??= () {
      final m = Uint32List((ways.length + 31) >> 5);
      for (var i = 0; i < ways.length; i++) {
        if (c.holds(ways[i])) m[i >> 5] |= 1 << (i & 31);
      }
      return m;
    }();
    int left(Iterable<Clue> clues) {
      final all = Uint32List((ways.length + 31) >> 5)..fillRange(0, (ways.length + 31) >> 5, 0xFFFFFFFF);
      for (final c in clues) {
        final m = maskOf(c);
        for (var i = 0; i < all.length; i++) {
          all[i] &= m[i];
        }
      }
      var sum = 0;
      for (var i = 0; i < ways.length; i++) {
        if (all[i >> 5] >> (i & 31) & 1 == 1) sum++;
      }
      return sum;
    }

    final clues = <Clue>[];
    var open = ways.length;
    for (final c in pool) {
      if (open == 1) break;
      if (c is IsClue && c.yes && clues.any((o) => o is IsClue && o.yes)) continue;
      final now = left([...clues, c]);
      if (now == open) continue;
      clues.add(c);
      open = now;
    }
    if (open != 1) return null;
    for (final c in [...clues]..shuffle(rnd)) {
      final less = [...clues]..remove(c);
      if (left(less) == 1) clues.remove(c);
    }
    if (clues.length > n + (order ? 4 : 2)) return null;
    // The ones that say most come last: there is something to do.
    clues.sort((a, b) => _weight(b).compareTo(_weight(a)));
    return ThreadsPuzzle(
      id: id,
      people: people,
      spots: spots,
      props: props,
      order: order,
      truth: truth,
      clues: clues,
      guilty: rnd.nextInt(n),
      mistakes: mistakes,
    );
  }

  static int _weight(Clue c) => switch (c) {
    IsClue(yes: true) => 5,
    PairClue(yes: true) => 4,
    BeforeClue() || BeforeMeClue() => 3,
    EitherClue() || OneOfClue() => 2,
    _ => 1,
  };

  static final _all = <(int, bool), List<List<List<int>>>>{};
  static List<List<List<int>>> _ways(int n, bool order) => _all[(n, order)] ??= () {
    final one = <List<int>>[];
    void go(List<int> so) {
      if (so.length == n) return one.add(so);
      for (var i = 0; i < n; i++) {
        if (!so.contains(i)) go([...so, i]);
      }
    }

    go(const []);
    return [
      for (final a in one)
        for (final b in one)
          if (order) ...[
            for (final c in one) [a, b, c],
          ] else
            [a, b],
    ];
  }();

  /// Clues that are true, some of every kind.
  List<Clue> _pool(int n, List<List<int>> truth) {
    final clues = <Clue>[], columns = truth.length;
    Value value(int c, int i) => (column: Column3.values[c], index: i);
    int other(int not) => (not + 1 + rnd.nextInt(n - 1)) % n;
    for (var c = 0; c < columns; c++) {
      for (var i = 0; i < n; i++) {
        final mine = truth[c][i];
        clues
          ..add(IsClue(i, value(c, mine)))
          ..add(IsClue(i, value(c, other(mine)), yes: false))
          ..add(EitherClue(i, value(c, mine), value(c, other(mine))))
          ..add(OneOfClue(i, other(i), value(c, mine)));
        for (var d = c + 1; d < columns; d++) {
          clues
            ..add(PairClue(value(c, mine), value(d, truth[d][i])))
            ..add(PairClue(value(c, mine), value(d, other(truth[d][i])), yes: false));
        }
      }
    }
    if (columns < 3) return clues;
    final turns = truth[2];
    for (var i = 0; i < n; i++) {
      for (var k = 0; k < n; k++) {
        if (turns[i] >= turns[k]) continue;
        final a = rnd.nextInt(2), b = rnd.nextInt(2);
        clues
          ..add(BeforeClue(value(a, truth[a][i]), value(b, truth[b][k]), next: turns[k] == turns[i] + 1 && rnd.nextBool()))
          ..add(BeforeMeClue(value(a, truth[a][i]), k))
          ..add(BeforeMeClue(value(b, truth[b][k]), i, after: true));
      }
    }
    return clues;
  }
}
