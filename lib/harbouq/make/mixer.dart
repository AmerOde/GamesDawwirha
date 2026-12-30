import 'dart:math';

import '../engine/content.dart';
import '../games/cipher.dart';
import '../games/eagle_eye.dart';
import '../games/liar.dart';
import '../games/mix.dart';
import '../games/safe.dart';
import '../games/threads.dart';
import '../games/witness.dart';
import '../harbouq_game.dart';
import '../scene/place.dart';
import '../scene/scene.dart';
import 'liar_maker.dart';
import 'safe_maker.dart';
import 'scene_maker.dart';
import 'threads_maker.dart';
import 'witness_maker.dart';

/// Makes a challenge of any game, as hard as it is asked for: 1 is for somebody
/// who has never played it, [top] is for nobody else. The same [Random] makes
/// the same ones on every phone.
class Mixer {
  Mixer(this.rnd, this.pools);
  final Random rnd;
  final Pools pools;

  static const top = 10;

  /// [turn] is how many of this game came before: none of the written ones
  /// comes twice as long as there are others.
  MixItem make(HarbouqGame game, int grade, {required String id, int turn = 0}) {
    final g = grade.clamp(1, top);
    final inner = switch (game) {
      HarbouqGame.eagleEye => eye(id, g),
      HarbouqGame.witness => witness(id, g),
      HarbouqGame.liar => liar(id, g, turn),
      HarbouqGame.safe => safe(id, g),
      HarbouqGame.cipher => cipher(id, g, turn),
      HarbouqGame.threads => threads(id, g),
      HarbouqGame.road || HarbouqGame.mystery || HarbouqGame.genius => throw ArgumentError.value(game),
    };
    return MixItem(gameSpecs[game]!, inner, seconds: secondsAt(game, g));
  }

  /// The time there is for one: what is harder takes longer, up to half as
  /// long again.
  static int secondsAt(HarbouqGame game, int grade) => (secondsFor[game]! * (1 + .05 * (grade - 1)) / 5).round() * 5;

  T _any<T>(List<T> from) => from[rnd.nextInt(from.length)];

  // عين الصقر

  static const _plain = [ChangeKind.gone, ChangeKind.swap, ChangeKind.extra, ChangeKind.big];
  static const _finer = [ChangeKind.tint, ChangeKind.flip, ChangeKind.small, ChangeKind.move];

  /// How many things, how many changes, how many of those are easy to see, and
  /// whether there is only the picture of a camera.
  static const _eyes = [
    (things: 7, changes: 2, plain: 2, camera: false),
    (things: 7, changes: 3, plain: 3, camera: false),
    (things: 8, changes: 3, plain: 2, camera: false),
    (things: 9, changes: 4, plain: 2, camera: false),
    (things: 7, changes: 3, plain: 2, camera: true),
    (things: 10, changes: 4, plain: 1, camera: false),
    (things: 10, changes: 5, plain: 2, camera: false),
    (things: 8, changes: 4, plain: 2, camera: true),
    (things: 11, changes: 5, plain: 1, camera: false),
    (things: 9, changes: 5, plain: 1, camera: true),
  ];

  /// The places there is room for that many things in.
  List<ScenePlace> _roomFor(int things) => [
    for (final p in ScenePlace.values)
      if (things <= most[p]!) p,
  ];

  /// How many things go into a place without a long search for a way.
  static const most = {
    ScenePlace.majlis: 12,
    ScenePlace.camp: 11,
    ScenePlace.fire: 9,
    ScenePlace.courtyard: 11,
    ScenePlace.city: 12,
    ScenePlace.room: 11,
    ScenePlace.stage: 10,
  };

  EyePuzzle eye(String id, int grade, {ScenePlace? place}) {
    final want = _eyes[grade - 1], scenes = SceneMaker(rnd);
    while (true) {
      final scene = scenes.scene(place ?? _any(_roomFor(want.things)), want.things);
      final kinds = [
        ...([..._plain]..shuffle(rnd)).take(want.plain),
        ...([..._finer]..shuffle(rnd)).take(want.changes - want.plain),
      ];
      if (scenes.changes(scene, kinds) case final changes?) {
        return EyePuzzle(id: id, scene: scene, changes: changes, camera: want.camera, mistakes: grade < 9 ? 3 : 2);
      }
    }
  }

  // شاهد عيان

  static const _there = AskKind.there, _absent = AskKind.absent, _where = AskKind.where, _count = AskKind.count, _changed = AskKind.changed;

  /// Either people, or things with these questions about them; and for how long.
  static const _sights = [
    (people: 0, things: 4, look: 7, asks: [_there, _where]),
    (people: 0, things: 5, look: 8, asks: [_absent, _where]),
    (people: 3, things: 0, look: 7, asks: [_there, _there]),
    (people: 0, things: 6, look: 8, asks: [_count, _there, _where]),
    (people: 0, things: 6, look: 8, asks: [_changed, _absent, _where]),
    (people: 4, things: 0, look: 8, asks: [_there, _there, _there]),
    (people: 0, things: 7, look: 9, asks: [_count, _changed, _where]),
    (people: 5, things: 0, look: 9, asks: [_there, _there, _there]),
    (people: 0, things: 8, look: 9, asks: [_count, _changed, _absent, _where]),
    (people: 6, things: 0, look: 10, asks: [_there, _there, _there, _there]),
  ];

  WitnessPuzzle witness(String id, int grade, {ScenePlace? place}) {
    final want = _sights[grade - 1], maker = WitnessMaker(rnd);
    return want.people > 0
        ? maker.people(id: id, count: want.people, look: want.look, asks: want.asks.length)
        : maker.scene(
            id: id,
            place: place ?? _any(_roomFor(want.things + 3)),
            things: want.things + (want.asks.contains(_count) ? 2 : 0),
            look: want.look,
            kinds: want.asks,
          );
  }

  // مين الكذّاب؟

  LiarPuzzle liar(String id, int grade, int turn) {
    final maker = LiarMaker(rnd);
    // One that somebody wrote, a picture, and the pure thinking, in turns.
    if (pools.stories.isNotEmpty && turn % 3 == 0) return pools.stories[turn ~/ 3 % pools.stories.length];
    if (turn % 3 == 1) {
      final things = 5 + grade ~/ 3;
      return maker.picture(id: id, place: _any(_roomFor(things)), things: things, count: grade < 7 ? 3 : 4, hard: grade > 6);
    }
    return maker.logic(id: id, count: grade < 6 ? 3 : 4, hard: grade > 5);
  }

  // اربط الخيوط

  /// What it was all about, of him and of her. Only on the road does it have
  /// to do with the masked one.
  static const _deeds = [
    ('خلّص القهوة كلها', 'خلّصت القهوة كلها'),
    ('أكل آخر حبة معمول', 'أكلت آخر حبة معمول'),
    ('نسى الثلاجة مفتوحة', 'نست الثلاجة مفتوحة'),
    ('خبّى الريموت', 'خبّت الريموت'),
    ('طفّى التلفزيون وقت المباراة', 'طفّت التلفزيون وقت المباراة'),
    ('كسر الفنجان وسكت', 'كسرت الفنجان وسكتت'),
    ('حط ملح بالشاهي بدال السكر', 'حطت ملح بالشاهي بدال السكر'),
    ('دق جرس الجيران وانحاش', 'دقت جرس الجيران وانحاشت'),
    ('علّم الببغاء يقول: حربوق نايم', 'علّمت الببغاء يقول: حربوق نايم'),
    ('غيّر نغمة جوال سلّوم', 'غيّرت نغمة جوال سلّوم'),
    ('عطى القطة عشا الضيوف', 'عطت القطة عشا الضيوف'),
    ('فقّع البالونات قبل الحفلة', 'فقّعت البالونات قبل الحفلة'),
    ('أخذ آخر سمبوسة وقال: مو أنا', 'أخذت آخر سمبوسة وقالت: مو أنا'),
    ('نام وهو يعد النجوم وخلّى النار شابّة', 'نامت وهي تعد النجوم وخلّت النار شابّة'),
  ];

  ThreadsPuzzle threads(String id, int grade) {
    final p = ThreadsMaker(rnd).make(id: id, count: grade < 7 ? 3 : 4, order: grade > 8 || (grade > 3 && grade < 7), mistakes: grade < 9 ? 2 : 1);
    final (he, she) = _any(_deeds);
    return p.about(p.people[p.guilty].she ? 'هي اللي $she!' : 'هو اللي $he!');
  }

  // افتح الخزنة

  // Four digits with six tries, each of them needed, take a phone too long to
  // find: with five they are as hard, and there at once.
  static const _safes = [
    (length: 3, of: 6, tries: 4, blank: true, pictures: false, lie: false),
    (length: 3, of: 8, tries: 4, blank: true, pictures: true, lie: false),
    (length: 3, of: 10, tries: 5, blank: true, pictures: false, lie: false),
    (length: 3, of: 8, tries: 5, blank: false, pictures: true, lie: false),
    (length: 3, of: 10, tries: 5, blank: false, pictures: false, lie: false),
    (length: 3, of: 8, tries: 5, blank: true, pictures: false, lie: true),
    (length: 4, of: 8, tries: 5, blank: true, pictures: true, lie: false),
    (length: 4, of: 8, tries: 5, blank: false, pictures: false, lie: false),
    (length: 3, of: 10, tries: 6, blank: false, pictures: false, lie: true),
    (length: 4, of: 10, tries: 5, blank: false, pictures: false, lie: false),
  ];

  SafePuzzle safe(String id, int grade) {
    final s = _safes[grade - 1];
    return SafeMaker(
      rnd,
    ).make(id: id, length: s.length, of: s.of, tries: s.tries, blank: s.blank, pictures: s.pictures, lie: s.lie, attempts: grade < 9 ? 3 : 2);
  }

  // فك الشفرة

  /// The next of the written sentences, with fewer letters known the harder it
  /// is to be.
  CipherPuzzle cipher(String id, int grade, int turn) {
    final p = pools.ciphers[turn % pools.ciphers.length];
    return CipherPuzzle(id: p.id, text: p.text, given: known(p, grade), meaning: p.meaning, from: p.from, mistakes: grade < 8 ? 3 : 2, hard: grade > 6);
  }

  /// The letters of [p] that are there from the start: fewer the harder it is,
  /// but, but for the hardest, something in every word to begin with.
  Set<String> known(CipherPuzzle p, int grade) {
    final all = [...p.letters], many = (all.length * (.62 - .04 * (grade - 1))).round();
    Set<String> some() => {...(all..shuffle(rnd)).take(many)};
    var best = some();
    for (var i = 0; i < 40 && grade < 9; i++) {
      if (p.words.every((w) => w.any((c) => best.contains(cipherKeyOf(c))))) break;
      best = some();
    }
    return best;
  }
}

/// A run without an end: challenge after challenge, always a little harder, of
/// one game or of all of them (تحدي الداهية). The same [seed] is the same run
/// on every phone: that is how two friends can play the same one.
class Run {
  Run(this.game, this.seed, Pools pools) {
    // The liar takes turns with two others, so only each third one is written.
    _pools = Pools(ciphers: _inOrder(pools.ciphers, 1, _longEnough), stories: _inOrder(pools.stories, 3, (s, grade) => s.hard == grade > 5));
  }

  final HarbouqGame game;
  final int seed;
  late final Pools _pools;

  /// [all] in an order of this run, but each where it [fits] how hard it is by
  /// then, as long as there are such. One of them comes in each [every]th turn
  /// of its game.
  List<T> _inOrder<T>(List<T> all, int every, bool Function(T, int grade) fits) {
    final left = [...all]..shuffle(Random(seed)), turns = _mixed ? _games.length : 1;
    return [for (var i = 0; i < all.length; i++) left.removeAt(max(0, left.indexWhere((x) => fits(x, gradeOf(i * every * turns)))))];
  }

  /// More letters are more to find out.
  static bool _longEnough(CipherPuzzle p, int grade) {
    final long = p.letters.length;
    return grade < 4 ? long < 11 : (grade < 7 ? long == 11 || long == 12 : long > 12);
  }

  /// What a run is called among the levels, for friends to find it.
  String get id => 's$seed';

  /// The seed in the [id] of a run, or null when it is not that of one.
  static int? seedOf(String id) => int.tryParse(RegExp(r'^s(\d{1,9})$').firstMatch(id)?.group(1) ?? '');

  static int newSeed() => 100000 + Random().nextInt(900000);

  bool get _mixed => game == HarbouqGame.genius;

  static const _games = HarbouqGame.puzzles;

  Random _random(int n) => Random((seed * 1000003 + n) & 0x3FFFFFFF);

  /// All the games in an order of their own, again and again.
  List<HarbouqGame> _bag(int k) {
    final bag = [..._games]..shuffle(_random(-1 - k));
    // The one that takes longest is not what it begins with, and none comes
    // twice in a row.
    if (k == 0) return bag..sort((a, b) => _late(a) - _late(b));
    if (_bagEnd(k - 1) == bag.first) bag.insert(1, bag.removeAt(0));
    return bag;
  }

  HarbouqGame _bagEnd(int k) => k == 0 ? _bag(0).last : ([..._games]..shuffle(_random(-1 - k))).last;

  static int _late(HarbouqGame g) => g == HarbouqGame.threads ? 1 : 0;

  int gradeOf(int i) => min(Mixer.top, 1 + i ~/ (_mixed ? 3 : 2));

  MixItem at(int i) {
    final (game, turn) = _mixed ? (_bag(i ~/ _games.length)[i % _games.length], i ~/ _games.length) : (this.game, i);
    return Mixer(_random(i), _pools).make(game, gradeOf(i), id: 'r$i', turn: turn);
  }
}
