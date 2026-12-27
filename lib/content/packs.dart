import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'content_file.dart';

/// [on] can be played, [soon] is shown locked, [hidden] is not shown.
enum PackState { on, soon, hidden }

/// A باقة: a card in assets/content/packs.json. Its questions are in the files
/// beside it, `<kind>_<id>.json`.
@immutable
class ContentPack {
  const ContentPack({required this.id, required this.name, required this.emoji, this.state = PackState.on, this.has = const {}, this.line = ''});

  factory ContentPack.fromJson(Map<String, dynamic> j) {
    // A state this version doesn't know is for a later one: nothing to show.
    final state = PackState.values.asNameMap()[j['state']] ?? PackState.hidden;
    final on = state == PackState.on;
    return ContentPack(
      id: j.text('id'),
      name: j.text('name'),
      emoji: j.text('emoji'),
      state: state,
      has: on ? j.texts('has').toSet() : const {},
      line: on ? j.text('line') : '',
    );
  }

  /// The pack every سهرة plays from: the chosen one's own items come on top of
  /// it, and it stands in for a pack that is gone.
  static const baseId = 'base';

  /// In the names of its files, and saved with every group: it never changes.
  final String id;
  final String name;
  final String emoji;

  final PackState state;
  bool get on => state == PackState.on;

  /// The kinds of content it has items of its own for (`ContentKind.file`).
  final Set<String> has;

  /// What سلّوم says when it is picked.
  final String line;
}

/// The cards, in the order they are shown. Without the base one there is no
/// game, so then this fails.
Future<List<ContentPack>> loadPacks(AssetBundle bundle) async {
  final ids = <String>{};
  final packs = (await ContentFile.read(bundle, 'packs.json')).list('items', (j) {
    final pack = ContentPack.fromJson(j);
    must(ids.add(pack.id), 'في كرتين لنفس الباقة "${pack.id}"');
    return pack;
  })..removeWhere((p) => p.state == PackState.hidden);
  must(packs.any((p) => p.id == ContentPack.baseId && p.on), 'ما في باقة أساسية');
  return packs;
}

/// The pack [id] when it can be played, else the base one: a pack may have gone
/// since the group chose it.
ContentPack packToPlay(List<ContentPack> packs, String id) =>
    packs.firstWhere((p) => p.on && p.id == id, orElse: () => packs.firstWhere((p) => p.id == ContentPack.baseId));

final packsProvider = FutureProvider<List<ContentPack>>((ref) => loadPacks(rootBundle));
