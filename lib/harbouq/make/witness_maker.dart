import 'dart:math';

import '../games/witness.dart';
import '../scene/place.dart';
import '../scene/prop.dart';
import '../scene/scene.dart';
import '../suspects.dart';
import 'scene_maker.dart';

/// Makes what a witness gets to see, and the questions about it. The same
/// [Random] makes the same ones.
class WitnessMaker {
  WitnessMaker(this.rnd) : _scenes = SceneMaker(rnd);
  final Random rnd;
  final SceneMaker _scenes;

  T _any<T>(List<T> from) => from[rnd.nextInt(from.length)];

  /// A [place] with [things] in it, and a question of each of these [kinds].
  WitnessPuzzle scene({required String id, required ScenePlace place, required int things, required int look, required List<AskKind> kinds, int mistakes = 1}) {
    while (true) {
      final many = kinds.contains(AskKind.count)
          ? _any([
              for (final p in place.things)
                if (p.size < .13 && p.home == Home.ground) p,
            ])
          : null;
      final scene = _scenes.scene(place, things, must: many == null ? const [] : List.filled(2 + rnd.nextInt(3), many));
      final asks = <Ask>[], used = <Prop>{?many};
      for (final kind in kinds) {
        if (_ask(scene, kind, used, many) case final ask?) asks.add(ask);
      }
      if (asks.length < kinds.length) continue;
      final puzzle = WitnessPuzzle(id: id, scene: scene, look: look, asks: asks, mistakes: mistakes);
      if (asks.every(puzzle.fits)) return puzzle;
    }
  }

  Ask? _ask(Scene scene, AskKind kind, Set<Prop> used, Prop? many) {
    int count(Prop p) => scene.things.where((t) => t.what == p).length;
    final single = [
      for (final (i, t) in scene.things.indexed)
        if (count(t.what) == 1 && !used.contains(t.what)) i,
    ]..shuffle(rnd);
    // What could have been there, but was not: things like those that were, first.
    final missing = {
      for (final i in single) ...scene.things[i].what.kin,
      ...([...scene.place.things]..shuffle(rnd)),
    }.where((p) => count(p) == 0 && !used.contains(p)).toList();
    switch (kind) {
      case AskKind.where:
        final here = single.where((i) => scene.things[i].what.home == Home.ground).firstOrNull;
        if (here == null) return null;
        used.add(scene.things[here].what);
        return Ask(kind, thing: here);
      case AskKind.there:
        if (single.isEmpty || missing.length < 3) return null;
        final right = scene.things[single.first].what;
        final wrong = [...right.kin.where((p) => missing.contains(p)), ...missing.where((p) => !right.kin.contains(p))].take(3);
        used.add(right);
        return Ask(kind, options: [right, ...wrong]..shuffle(rnd));
      case AskKind.absent:
        if (single.length < 3 || missing.isEmpty) return null;
        final right = missing.first, there = [for (final i in single.take(3)) scene.things[i].what];
        used.addAll([right, ...there]);
        return Ask(kind, options: [right, ...there]..shuffle(rnd));
      case AskKind.count:
        final n = count(many!), from = max(1, n - 1 - rnd.nextInt(2));
        return Ask(kind, of: many, numbers: [for (var i = 0; i < 4; i++) from + i]);
      case AskKind.changed:
        final kinds = [ChangeKind.swap, ChangeKind.tint, ChangeKind.move]..shuffle(rnd);
        for (final k in kinds) {
          final change = _scenes.changes(scene, [k])?.single;
          if (change == null || used.contains(scene.things[change.thing].what) || used.contains(change.to)) continue;
          used.add(scene.things[change.thing].what);
          return Ask(kind, change: change);
        }
        return null;
      case AskKind.who || AskKind.what:
        return null;
    }
  }

  /// Things people carry around.
  static const _carried = [
    Prop.camera, Prop.suitcase, Prop.backpack, Prop.guitar, Prop.drum, Prop.gift, Prop.lantern, Prop.oldKey, Prop.envelope, Prop.football, Prop.falcon, //
    Prop.cat, Prop.books, Prop.radio, Prop.basket, Prop.watermelon, Prop.balloon, Prop.teddy, Prop.topHat, Prop.dallah, Prop.tulip, Prop.parrot,
  ];

  /// Photos of [count] people, each with something; [asks] questions.
  WitnessPuzzle people({required String id, required int count, required int look, required int asks, int mistakes = 1}) {
    final who = ([...Suspect.values]..shuffle(rnd)).take(count).toList(), has = <Prop>[];
    for (final p in [..._carried]..shuffle(rnd)) {
      // Nothing that could be taken for something else on so small a picture.
      if (has.length < count && !has.any((h) => h.kin.contains(p))) has.add(p);
    }
    final all = [for (var i = 0; i < count; i++) (who: who[i], has: has[i])], turn = [...all]..shuffle(rnd);
    return WitnessPuzzle(
      id: id,
      people: all,
      look: look,
      mistakes: mistakes,
      asks: [
        for (final (i, s) in turn.take(asks).indexed)
          if (i.isEven)
            Ask(AskKind.who, of: s.has)
          else
            Ask(
              AskKind.what,
              person: s.who,
              options: [
                s.has,
                ...([...has]
                      ..remove(s.has)
                      ..shuffle(rnd))
                    .take(3),
              ]..shuffle(rnd),
            ),
      ],
    );
  }
}
