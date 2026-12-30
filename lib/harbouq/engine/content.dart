import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../content/content_file.dart';
import '../../content/release/content_control.dart';
import '../games/cipher.dart';
import '../games/liar.dart';
import '../games/mix.dart';
import '../harbouq_game.dart';

/// What is played in one go: one challenge after another, of any of the games.
@immutable
class HarbouqLevel {
  const HarbouqLevel({
    required this.id,
    this.number = 0,
    required this.title,
    this.why,
    this.found,
    this.chapter,
    this.items = const [],
    this.more,
    this.lives = 0,
    this.hintBudget,
    this.boss = false,
    this.chest = 0,
  });

  /// A stop of the road, as it is written in `road.json`. The challenges are
  /// read by themselves: one that can't be played is only left out.
  factory HarbouqLevel.fromJson(Map<String, dynamic> j, {int number = 0, List<MixItem> items = const []}) => HarbouqLevel(
    id: j.text('id'),
    number: number,
    title: j.text('title'),
    why: j.text('why'),
    found: j.text('found'),
    chapter: j.text('chapter'),
    items: items,
    lives: j['lives'] as int? ?? 0,
    boss: j['boss'] as bool? ?? false,
    chest: j['chest'] as int? ?? 0,
  );

  /// What saves and challenge codes know it by: unlike its place, it never
  /// changes.
  final String id;

  /// Its place in its chapter, from 1.
  final int number;
  final String title;

  /// What it has to do with the case, and what came of it: حربوق says the one
  /// before it starts and the other when it is done.
  final String? why, found;

  /// The chapter of the road it is in.
  final String? chapter;
  final List<MixItem> items;

  /// Makes the challenges one by one where there is no end to them.
  final MixItem Function(int i)? more;

  /// How many there are, or null when there is no end.
  int? get count => more == null ? items.length : null;

  /// Wrong answers allowed before it ends; 0 means no limit.
  final int lives;

  /// Hints for all of it; null means each challenge's own.
  final int? hintBudget;

  /// The last stop of a chapter.
  final bool boss;

  /// How many lenses lie in the chest that is opened by it; 0 when there is
  /// none.
  final int chest;
}

/// The challenges that somebody wrote, for the games that can't make up all of
/// theirs: sentences to decode, and stories with a liar in them.
@immutable
class Pools {
  const Pools({this.ciphers = const [], this.stories = const []});
  final List<CipherPuzzle> ciphers;
  final List<LiarPuzzle> stories;

  static Future<Pools> load(AssetBundle files) async {
    final [ciphers, stories] = await Future.wait([for (final g in games) ContentFile.read(files, 'harbouq/${g.id}.json')]);
    return Pools(ciphers: ciphers.list('items', CipherPuzzle.fromJson), stories: stories.list('items', LiarPuzzle.fromJson));
  }

  /// The games that have a file with written challenges.
  static const games = [HarbouqGame.cipher, HarbouqGame.liar];
}

final poolsProvider = FutureProvider<Pools>((ref) => Pools.load(ref.watch(contentProvider)));
