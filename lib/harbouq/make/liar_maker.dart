import 'dart:math';

import '../games/liar.dart';
import '../scene/place.dart';
import '../scene/prop.dart';
import '../scene/scene.dart';
import '../suspects.dart';
import 'scene_maker.dart';

/// Makes people of whom exactly one lies, and what they say. The same [Random]
/// makes the same ones.
class LiarMaker {
  LiarMaker(this.rnd);
  final Random rnd;

  T _any<T>(List<T> from) => from[rnd.nextInt(from.length)];

  /// What gets lost: all of them are a «she», for «مين اللي أخذها؟».
  static const _lost = [Prop.dallah, Prop.camera, Prop.mantelClock, Prop.incense, Prop.topHat, Prop.gift, Prop.suitcase, Prop.bicycle];

  /// «مين اللي أخذها؟»: nothing but what [count] people say of one another.
  /// [story] says what is gone, which has to be a «she».
  LiarPuzzle logic({required String id, int count = 3, bool hard = false, String? story}) {
    while (true) {
      final who = ([...Suspect.others]..shuffle(rnd)).take(count).toList();
      final taker = rnd.nextInt(count), liar = rnd.nextInt(count);
      final claims = <Claim>[];
      for (var i = 0; i < count; i++) {
        if (_claim(i, count, taker, liar, claims) case final c?) claims.add(c);
      }
      if (claims.length < count || claims.where((c) => c.kind == 'not' && c.about.single == '${claims.indexOf(c)}').length > 1) continue;
      final lost = _any(_lost);
      final puzzle = LiarPuzzle(
        id: id,
        story: story ?? '${lost.title} اختفت، وواحد من هالـ${count == 3 ? 'ثلاثة' : 'أربعة'} هو اللي أخذها. اثنين يمكن يتهمون بعض.. بس اللي يكذب واحد!',
        statements: [for (final (i, c) in claims.indexed) (who: who[i], says: _says(c, who, i), claim: c)],
        liar: who[liar],
        taker: who[taker],
        explanation: '${who[liar].she ? 'الكذّابة' : 'الكذّاب'} ${who[liar].name}. الباقين صادقين، وكلامهم ما يركب إلا إذا اللي أخذها ${who[taker].name}.',
        hints: [
          'جرّب كل واحد: لو كان هو الكذّاب، يركب كلام الباقين؟',
          'كلام ${who[_any([for (var i = 0; i < count; i++)
            if (i != liar) i])].name} صحيح',
        ],
        hard: hard || count > 3,
      );
      if (puzzle.ways.length == 1) return puzzle;
    }
  }

  /// Something for [me] to say that is true, or not true from the liar.
  Claim? _claim(int me, int count, int taker, int liar, List<Claim> before) {
    final others = [
      for (var i = 0; i < count; i++)
        if (i != me) i,
    ]..shuffle(rnd);
    final all = [
      Claim('not', ['$me']),
      for (final o in others) ...[
        Claim('took', ['$o']),
        Claim('not', ['$o']),
        Claim('lies', ['$o']),
      ],
      if (count > 2) Claim('either', ['${others[0]}', '${others[1]}']),
    ]..shuffle(rnd);
    for (final c in all) {
      if (before.any((b) => '$b' == '$c')) continue;
      final truth = switch (c.kind) {
        'took' => taker == int.parse(c.about[0]),
        'not' => taker != int.parse(c.about[0]),
        'lies' => liar == int.parse(c.about[0]),
        _ => c.about.map(int.parse).contains(taker),
      };
      if (truth == (me != liar)) return c;
    }
    return null;
  }

  String _says(Claim c, List<Suspect> who, int me) {
    final n = int.parse(c.about[0]), o = who[n];
    return switch (c.kind) {
      'not' when n == me => _any(const ['والله ما أخذتها أنا', 'أنا ما أخذتها، فتّشوني', 'مو أنا اللي أخذها']),
      'not' => o.she ? '${o.name} ما أخذتها، أضمنها' : '${o.name} ما أخذها، أضمنه',
      'took' => o.she ? '${o.name} هي اللي أخذتها' : '${o.name} هو اللي أخذها',
      'lies' => o.she ? 'لا تصدّقون ${o.name}، تكذب' : 'لا تصدّقون ${o.name}، يكذب',
      _ => 'اللي أخذها يا ${o.name} يا ${who[int.parse(c.about[1])].name}',
    };
  }

  /// «قارن كلامهم بالصورة»: a [place] with [things] in it, and what [count]
  /// people say was there.
  LiarPuzzle picture({required String id, required ScenePlace place, required int things, int count = 3, bool hard = false}) {
    while (true) {
      final scene = SceneMaker(rnd).scene(place, things, sky: 0), who = ([...Suspect.others]..shuffle(rnd)).take(count).toList();
      final liar = rnd.nextInt(count), claims = <Claim>[], used = <String>{};
      for (var i = 0; i < count; i++) {
        if (_seen(scene, i != liar, used, claims) case final c?) claims.add(c);
      }
      if (claims.length < count) continue;
      return LiarPuzzle(
        id: id,
        story: 'الكاميرا صوّرت المكان، وواحد كلامه ما يطابق الصورة.',
        scene: scene,
        statements: [for (final (i, c) in claims.indexed) (who: who[i], says: _tells(c), claim: c)],
        liar: who[liar],
        explanation: '${who[liar].name} ${who[liar].she ? 'تكذب' : 'يكذب'}: ${_truth(claims[liar], scene)}.',
        hints: [
          'خذ كلام كل واحد لحاله، ودوّر الشي بالصورة',
          'كلام ${who[_any([for (var i = 0; i < count; i++)
            if (i != liar) i])].name} صحيح',
        ],
        hard: hard,
      );
    }
  }

  Claim? _seen(Scene scene, bool honest, Set<String> used, List<Claim> before) {
    final there = [
      for (final t in scene.things)
        if (!used.contains(t.what.id)) t,
    ]..shuffle(rnd);
    final kinds = ['left', 'left', 'front', 'there', 'absent']..shuffle(rnd);
    for (final kind in kinds) {
      // Two of the same kind are enough.
      if (before.where((c) => c.kind == kind).length > 1) continue;
      if (kind == 'there' || kind == 'absent') {
        final present = (kind == 'there') == honest;
        final missing = {
          for (final t in there) ...t.what.kin,
        }.where((p) => p.home == Home.ground && scene.things.every((t) => t.what != p) && !used.contains(p.id)).toList();
        if (present ? there.isEmpty : missing.isEmpty) continue;
        final what = present ? there.first.what : _any(missing);
        used.add(what.id);
        return Claim(kind, [what.id]);
      }
      for (final a in there) {
        for (final b in there) {
          if (a == b) continue;
          final c = Claim(kind, [a.what.id, b.what.id]);
          if (c.seenIn(scene) != honest) continue;
          used.addAll(c.about);
          return c;
        }
      }
    }
    return null;
  }

  String _tells(Claim c) {
    final a = Prop.of(c.about[0]), was = a.she ? 'كانت' : 'كان';
    return switch (c.kind) {
      'there' => 'شفت ${a.title} بعيني، $was هناك',
      'absent' => 'ما كان فيه ${a.one} أبداً',
      'left' => '${a.title} $was على يسار ${Prop.of(c.about[1]).title}',
      _ => '${a.title} $was أقرب لنا من ${Prop.of(c.about[1]).title}',
    };
  }

  /// What the picture says to a lie.
  String _truth(Claim c, Scene scene) {
    final a = Prop.of(c.about[0]), was = a.she ? 'كانت' : 'كان';
    return switch (c.kind) {
      'there' => 'ما كان فيه ${a.one} بالصورة',
      'absent' => '${a.title} $was موجود${a.she ? 'ة' : ''}',
      'left' => '${a.title} $was على يمين ${Prop.of(c.about[1]).title}',
      _ => '${a.title} $was أبعد عنّا من ${Prop.of(c.about[1]).title}',
    };
  }
}
