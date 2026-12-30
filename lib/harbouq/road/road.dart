import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/content_file.dart';
import '../../content/release/content_control.dart';
import '../../core/remote.dart';
import '../../core/remote_control.dart';
import '../../features/host/salloum.dart' show HostMood;
import '../../widgets/background_theme.dart';
import '../engine/content.dart';
import '../engine/progress.dart';
import '../games/mix.dart';
import '../harbouq_game.dart';
import '../host/harbouq.dart';
import '../make/mixer.dart';
import '../scene/prop.dart';
import '../suspects.dart';

/// The poses of the masked one.
enum ThiefPose {
  idle,
  laugh,
  grab,
  run,
  sneak,
  caught;

  String get asset => 'assets/images/harbouq/thief/thief_$name.webp';
}

/// One thing that is said in the story, and who says it: حربوق, the masked one,
/// سلّوم, somebody of the neighbourhood, or nobody, when it is only told.
@immutable
class Beat {
  const Beat(this.text, {this.mood, this.pose, this.host, this.who});

  factory Beat.fromJson(Map<String, dynamic> j) {
    T one<T extends Enum>(List<T> all, String key, String usual) =>
        all.asNameMap()[j[key] ?? usual] ?? (throw FormatException('ما في "$key" اسمه "${j[key]}"'));
    final text = j.text('text');
    return switch (j['who'] ?? 'harbouq') {
      'harbouq' => Beat(text, mood: one(HarbouqMood.values, 'mood', 'normal')),
      'thief' => Beat(text, pose: one(ThiefPose.values, 'pose', 'idle')),
      'salloum' => Beat(text, host: one(HostMood.values, 'mood', 'normal')),
      'told' => Beat(text),
      final who => Beat(text, who: Suspect.byId(who as String)),
    };
  }

  final String text;
  final HarbouqMood? mood;
  final ThiefPose? pose;
  final HostMood? host;
  final Suspect? who;

  /// The name on the plate, or null when it is only told.
  String? get name => mood != null
      ? 'حربوق'
      : pose != null
      ? 'الملثّم'
      : host != null
      ? 'سلّوم'
      : who?.name;

  /// The picture of whoever says it.
  String? get asset => mood?.asset ?? pose?.asset ?? host?.asset ?? who?.asset;
}

/// One of those who can be the masked one, for the player to accuse. An
/// innocent one comes with what حربوق says to that.
typedef Accused = ({Suspect who, String? says});

extension Verdict on Accused {
  bool get isGuilty => says == null;
}

/// A chapter of the road: a place, something that was stolen there, and the
/// stops on the way to it.
@immutable
class Chapter {
  const Chapter({
    required this.id,
    this.number = 0,
    required this.title,
    required this.scene,
    required this.treasure,
    required this.lost,
    required this.fact,
    required this.opening,
    required this.ending,
    this.accused = const [],
    this.stops = const [],
  });

  factory Chapter.fromJson(Map<String, dynamic> j, {int number = 0, List<HarbouqLevel> stops = const []}) => Chapter(
    id: j.text('id'),
    number: number,
    title: j.text('title'),
    scene: GameScene.values.asNameMap()[j.text('scene')] ?? (throw FormatException('ما في مكان اسمه "${j['scene']}"')),
    treasure: Prop.read(j, 'treasure'),
    lost: j.text('lost'),
    fact: j.text('fact'),
    opening: [for (final b in j.objects('opening')) Beat.fromJson(b)],
    ending: [for (final b in j.objects('ending')) Beat.fromJson(b)],
    accused: [
      if (j.containsKey('accuse'))
        for (final a in j.objects('accuse')) (who: Suspect.byId(a.text('who')), says: a['guilty'] == true ? null : a.text('says')),
    ],
    stops: stops,
  );

  final String id;
  final int number;
  final String title;
  final GameScene scene;

  /// What was stolen: its picture, and what it is called.
  final Prop treasure;
  final String lost;

  /// What is known about the masked one after it, for the notebook.
  final String fact;

  /// What is told before the first stop and after the last one.
  final List<Beat> opening, ending;

  /// Those the player has to pick the masked one from before the ending, if it
  /// comes to that in this chapter.
  final List<Accused> accused;
  final List<HarbouqLevel> stops;

  /// The name of its opening and its ending in [HarbouqProgress.told].
  String get openingId => '${id}_opening';
  String get endingId => '${id}_ending';
}

/// The road after the masked one, from the first stop to the last.
@immutable
class Road {
  const Road(this.chapters);
  final List<Chapter> chapters;

  Iterable<HarbouqLevel> get stops => chapters.expand((c) => c.stops);

  HarbouqLevel? byId(String id) => stops.where((s) => s.id == id).firstOrNull;

  /// The one [by] places further on, or null beyond the ends.
  HarbouqLevel? _from(String id, int by) {
    final all = stops.toList(), i = all.indexWhere((s) => s.id == id);
    return i < 0 ? null : all.elementAtOrNull(i + by < 0 ? all.length : i + by);
  }

  HarbouqLevel? after(String id) => _from(id, 1);
  HarbouqLevel? before(String id) => _from(id, -1);
  Chapter chapterOf(HarbouqLevel stop) => chapters.firstWhere((c) => c.id == stop.chapter);

  /// Whether the way to [stop] is free: the first is always open, each one
  /// after that needs a star on the one before it.
  bool isOpen(HarbouqLevel stop, HarbouqProgress p) => p.isOpen(HarbouqGame.road, stop.id, before: before(stop.id)?.id);

  /// Where it goes on: the first stop without a star. Null at the end of the
  /// road.
  HarbouqLevel? next(HarbouqProgress p) => stops.where((s) => p.record(HarbouqGame.road, s.id).stars == 0).firstOrNull;

  /// Whether all of a chapter has been played, so that its treasure is back.
  static bool isDone(Chapter c, HarbouqProgress p) => c.stops.isNotEmpty && c.stops.every((s) => p.record(HarbouqGame.road, s.id).stars > 0);

  int starsIn(Chapter c, HarbouqProgress p) => c.stops.fold(0, (sum, s) => sum + p.record(HarbouqGame.road, s.id).stars);

  /// Reads the road out of its two files. A challenge that can't be played is
  /// left out of its stop, a stop with none left and a chapter without stops
  /// are left out as well. Where [remote] switched a game off, one of another
  /// game stands in for each of its challenges.
  static Future<Road> load(AssetBundle files, {Remote remote = const Remote()}) async {
    final [chapters, road] = await Future.wait([ContentFile.read(files, 'harbouq/chapters.json'), ContentFile.read(files, 'harbouq/road.json')]);
    final ids = <String>{}, stops = <String, List<HarbouqLevel>>{};
    var read = 0;
    // Those that can be made up out of nothing.
    final others = [
      for (final g in const [HarbouqGame.witness, HarbouqGame.safe, HarbouqGame.eagleEye])
        if (remote.isOn(g)) g,
    ];
    MixItem challenge(Map<String, dynamic> j) {
      final item = MixItem.fromJson(j);
      read++;
      if (remote.isOn(item.game) || others.isEmpty) return item;
      return Mixer(Random(read), const Pools()).make(others[read % others.length], 1 + ids.length ~/ 6, id: item.id);
    }

    road.list('levels', (j) {
      final id = j.text('id');
      must(ids.add(id), 'في محطتين اسمهم "$id"');
      final items = ContentFile.readEach(j['items'] as List, challenge, where: '${road.name} $id item').nonNulls.toList();
      must(items.isNotEmpty, 'ولا تحدي بهالمحطة بينلعب');
      final here = stops.putIfAbsent(j.text('chapter'), () => []), stop = HarbouqLevel.fromJson(j, number: here.length + 1, items: items);
      here.add(stop);
      return stop;
    });
    var number = 0;
    final all = chapters.list('items', (j) {
      final here = stops[j.text('id')];
      must(here != null, 'فصل بدون محطات');
      final chapter = Chapter.fromJson(j, number: number + 1, stops: here!);
      number++;
      return chapter;
    });
    must(all.isNotEmpty, 'ولا فصل بينلعب');
    return Road(all);
  }
}

/// What is switched off after it was read doesn't change it.
final roadProvider = FutureProvider<Road>((ref) => Road.load(ref.watch(contentProvider), remote: ref.read(remoteProvider)));
