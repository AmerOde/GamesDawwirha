import 'dart:math';

import '../scene/place.dart';
import '../scene/prop.dart';
import '../scene/scene.dart';

/// Lays out scenes, and changes things in them so that it can be seen, but not
/// at once. The same [Random] makes the same scenes.
class SceneMaker {
  SceneMaker(this.rnd);
  final Random rnd;

  /// No more of a thing than this may be behind another one.
  static const hidden = .16;

  /// A [place] with [count] things in it, [must] among them.
  Scene scene(ScenePlace place, int count, {List<Prop> must = const [], int sky = 1}) {
    while (true) {
      if (_try(place, count, must, place.sky == null ? 0 : sky) case final things?) return Scene(place, things);
    }
  }

  List<Placed>? _try(ScenePlace place, int count, List<Prop> must, int sky) {
    final up = [
      for (final p in Prop.values)
        if (p.home == Home.sky && p != Prop.sun && p != Prop.sparkle && !must.contains(p)) p,
    ]..shuffle(rnd);
    final aloft = [...must.where((p) => p.home == Home.sky)];
    aloft.addAll(up.take(max(0, sky - aloft.length)));
    final below = [...must.where((p) => p.home == Home.ground)];
    below.addAll(([...place.things.where((p) => p.home == Home.ground && !below.contains(p))]..shuffle(rnd)).take(count - aloft.length - below.length));
    if (below.length + aloft.length < count) return null;
    // The big ones are mostly at the back, or they would hide the others.
    double rank(Prop p) => p.size + rnd.nextDouble() * .05;
    final ranks = {for (final p in below) p: rank(p)};
    below.sort((a, b) => ranks[b]!.compareTo(ranks[a]!));
    final lines = place.lines, wide = [for (final l in lines) (l.to - l.from) / place.nearness(l.y)], all = wide.fold(0.0, (a, b) => a + b);
    final shares = [for (final w in wide) (below.length * w / all).floor()];
    for (var left = below.length - shares.fold<int>(0, (a, b) => a + b); left > 0; left--) {
      shares[lines.length - 1 - (left % lines.length)]++;
    }
    final things = <Placed>[];
    var next = 0;
    for (final (i, line) in lines.indexed) {
      final here = below.sublist(next, next += shares[i])..shuffle(rnd);
      final gap = (line.to - line.from) / max(1, here.length);
      for (final (k, p) in here.indexed) {
        final x = line.from + gap * (k + .5) + (rnd.nextDouble() - .5) * gap * .34;
        final y = line.y + (rnd.nextDouble() - .5) * .05;
        things.add(Placed(p, _round(x), _round(min(y, .985)), flip: p.flips && rnd.nextInt(3) == 0));
      }
    }
    if (place.sky case final air?) {
      final gap = air.width / max(1, aloft.length);
      for (final (k, p) in aloft.indexed) {
        things.add(Placed(p, _round(air.left + gap * (k + .25 + rnd.nextDouble() * .5)), _round(air.top + rnd.nextDouble() * air.height), size: .85));
      }
    }
    final scene = Scene(place, things);
    return things.every(scene.holds) && fits(scene) ? things : null;
  }

  static double _round(double v) => (v * 1000).round() / 1000;

  /// Nothing hides anything else.
  static bool fits(Scene s) {
    for (final (i, a) in s.things.indexed) {
      for (final b in s.things.skip(i + 1)) {
        if (s.overlap(a, b) > hidden) return false;
      }
    }
    return true;
  }

  /// Differences of these [kinds] in [scene], each on a thing of its own; null
  /// when there is no way to have them all there.
  List<SceneChange>? changes(Scene scene, List<ChangeKind> kinds) {
    for (var attempt = 0; attempt < 60; attempt++) {
      final free = [for (var i = 0; i < scene.things.length; i++) i]..shuffle(rnd);
      final found = <SceneChange>[];
      for (final kind in kinds) {
        for (final i in free) {
          if (_change(scene, i, kind, found) case final c?) {
            found.add(c);
            free.remove(i);
            break;
          }
        }
      }
      if (found.length == kinds.length) return found;
    }
    return null;
  }

  SceneChange? _change(Scene scene, int i, ChangeKind kind, List<SceneChange> others) {
    final t = scene.things[i];
    SceneChange? c;
    switch (kind) {
      case ChangeKind.gone || ChangeKind.extra:
        c = SceneChange(i, kind);
      case ChangeKind.big || ChangeKind.small:
        c = t.size == 1 ? SceneChange(i, kind) : null;
      case ChangeKind.swap:
        final there = {for (final o in scene.things) o.what, for (final o in others) ?o.to};
        final kin = [...t.what.kin.where((p) => p.home == t.what.home && !there.contains(p))];
        if (kin.isNotEmpty) c = SceneChange(i, kind, to: kin[rnd.nextInt(kin.length)]);
      case ChangeKind.flip:
        c = t.what.flips ? SceneChange(i, kind) : null;
      case ChangeKind.tilt:
        c = t.what.tilts ? SceneChange(i, kind) : null;
      case ChangeKind.tint:
        c = t.what.tints ? SceneChange(i, kind, turn: const [130, 180, 230][rnd.nextInt(3)]) : null;
      case ChangeKind.move:
        if (t.what.home == Home.sky) return null;
        final x = _round(t.x + (rnd.nextBool() ? 1 : -1) * (.09 + rnd.nextDouble() * .06));
        if (x > 0 && x < 1) c = SceneChange(i, kind, x: x, y: t.y);
    }
    if (c == null) return null;
    // It still has to fit in between the others.
    final after = c.apply(t);
    if (after == null) return c;
    if (!scene.holds(after)) return null;
    for (final (k, o) in scene.things.indexed) {
      if (k == i) continue;
      final now = others.where((d) => d.thing == k).firstOrNull;
      for (final state in {o, if (now != null) ?now.apply(o)}) {
        if (scene.overlap(after, state) > hidden) return null;
      }
    }
    return c;
  }
}
