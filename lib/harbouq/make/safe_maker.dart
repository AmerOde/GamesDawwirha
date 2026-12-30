import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../games/safe.dart';
import '../scene/prop.dart';

/// Makes safes whose combination the thief's failed tries give away, and never
/// two of them. The same [Random] makes the same safes.
class SafeMaker {
  SafeMaker(this.rnd);
  final Random rnd;

  /// What he takes for signs on a safe without digits: small, and nothing like
  /// one another.
  static const signs = [Prop.dallah, Prop.falcon, Prop.star, Prop.key, Prop.palm, Prop.moon, Prop.lantern, Prop.camel];

  /// What may be in one.
  static const loot = [Prop.dallah, Prop.oldKey, Prop.envelope, Prop.incense, Prop.camera, Prop.radio, Prop.mantelClock, Prop.lantern, Prop.gift, Prop.falcon];

  /// A combination of [length] out of [of] digits or signs, and [tries] tries.
  /// With [blank], one of them is all wrong: the best place to begin.
  SafePuzzle make({
    required String id,
    int length = 3,
    int of = 10,
    int tries = 5,
    bool blank = true,
    bool pictures = false,
    bool lie = false,
    int attempts = 3,
  }) {
    while (true) {
      if (_try(id, length, of, tries, blank, pictures, lie, attempts) case final safe?) return safe;
    }
  }

  List<int> _code(int length, int of) => ([for (var i = 0; i < of; i++) i]..shuffle(rnd)).take(length).toList();

  SafePuzzle? _try(String id, int length, int of, int tries, bool blank, bool pictures, bool lie, int attempts) {
    final code = _code(length, of);
    final rows = <List<int>>[];
    var guard = 0;
    while (rows.length < tries && guard++ < 400) {
      final guess = _code(length, of), said = SafeTry.of(guess, code), hits = said.placed + said.elsewhere;
      if (rows.any((r) => listEquals(r, guess))) continue;
      final empty = rows.any((r) => SafeTry.of(r, code).hits == 0);
      // One row that says nothing is right, if at all, and none that says too much.
      if (hits == 0 ? !blank || empty : hits >= length) continue;
      if (blank && !empty && rows.length == tries - 1 && hits > 0) continue;
      // Three rows with the same word are dull.
      if (rows.where((r) => SafeTry.of(r, code).says == said.says).length >= 2) continue;
      rows.add(guess);
    }
    if (rows.length < tries) return null;
    rows.shuffle(rnd);
    ({int row, int placed, int elsewhere})? lied;
    if (lie) {
      final row = rnd.nextInt(tries), truth = SafeTry.of(rows[row], code);
      final others = [
        for (var p = 0; p < length; p++)
          for (var e = 0; p + e < length; e++)
            if ((p, e) != truth.says) (p, e),
      ];
      final (p, e) = others[rnd.nextInt(others.length)];
      lied = (row: row, placed: p, elsewhere: e);
    }
    if (!_enough(code, rows, of, lied, needed: !lie && !(blank && length < 4))) return null;
    return SafePuzzle(
      id: id,
      code: code,
      guesses: rows,
      signs: pictures ? signs.take(of).toList() : null,
      loot: loot[rnd.nextInt(loot.length)],
      lie: lied,
      attempts: attempts,
      count: of,
    );
  }

  /// Whether nothing but [code] goes with the [rows], and with [needed] that
  /// none of them is there for nothing. All of it in one look at every
  /// combination: a phone would feel it otherwise.
  bool _enough(List<int> code, List<List<int>> rows, int of, ({int row, int placed, int elsewhere})? lie, {bool needed = false}) {
    final said = [
      for (final (i, r) in rows.indexed)
        if (lie != null && lie.row == i) SafeTry(r, lie.placed, lie.elsewhere).said else SafeTry.saidTo(r, code),
    ];
    // Where each digit stands in each row, or -1.
    final places = [for (final r in rows) _places(r, of)];
    final most = lie == null ? 0 : 1, all = (1 << rows.length) - 1;
    var found = 0, alone = 0;
    for (final so in SafePuzzle.codes(code.length, of)) {
      var wrong = 0, last = 0;
      for (var i = 0; i < rows.length && wrong < 2; i++) {
        final at = places[i];
        var says = 0;
        for (var k = 0; k < so.length; k++) {
          final there = at[so[k]];
          if (there >= 0) says += there == k ? SafeTry.one : 1;
        }
        if (says != said[i]) {
          wrong++;
          last = 1 << i;
        }
      }
      if (wrong == most && ++found > 1) return false;
      // Only this row rules it out: without it there would be two.
      if (wrong == 1) alone |= last;
    }
    return found == 1 && (!needed || alone == all);
  }

  static Int8List _places(List<int> row, int of) {
    final at = Int8List(of)..fillRange(0, of, -1);
    for (final (i, n) in row.indexed) {
      at[n] = i;
    }
    return at;
  }
}
