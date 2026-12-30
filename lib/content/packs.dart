import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/remote_control.dart';
import '../core/times.dart';
import '../core/version.dart';
import 'audience.dart';
import 'content_file.dart';
import 'release/content_control.dart';

/// [on] can be played, [soon] is shown locked, [hidden] is not shown.
enum PackState { on, soon, hidden }

/// A باقة: a card in assets/content/packs.json. Its questions are in the files
/// beside it, `<kind>_<id>.json`.
@immutable
class ContentPack {
  const ContentPack({
    required this.id,
    required this.name,
    required this.emoji,
    this.art,
    this.state = PackState.on,
    this.from,
    this.to,
    this.countries = const {},
    this.share = 100,
    this.needsUpdate = false,
    this.opens = true,
    this.has = const {},
    this.line = '',
    this.says = const {},
  });

  factory ContentPack.fromJson(Map<String, dynamic> j) {
    final id = j.text('id');
    // The base pack is there for everyone, always.
    final limits = id == baseId ? const <String, dynamic>{} : j;
    // A state this version doesn't know is for a later one: nothing to show.
    final state = PackState.values.asNameMap()[j['state']] ?? PackState.hidden;
    final from = limits.moment('from'), to = limits.moment('to');
    must(from == null || to == null || to.isAfter(from), '"to" لازم يكون بعد "from"');
    final countries = limits['countries'] == null ? const <String>{} : limits.texts('countries').toSet();
    must(countries.every(RegExp(r'^[A-Z]{2}$').hasMatch), 'الدولة بتنكتب بحرفين إنجليزي كبار، مثل "SA"');
    final share = limits['share'] ?? 100;
    must(share is int && share >= 0 && share <= 100, 'النسبة (share) رقم من 0 لـ100');
    final needsUpdate = limits['app'] != null && olderThan(limits.text('app'));
    // Nothing in the game can sell a pack yet, so one that isn't free stays locked.
    final free = (limits['access'] ?? 'free') == 'free';
    final opens = free && !needsUpdate && (state == PackState.on || state == PackState.soon && from != null);
    return ContentPack(
      id: id,
      name: j.text('name'),
      emoji: j.text('emoji'),
      art: j['art'] == null ? null : j.text('art'),
      state: state,
      from: from,
      to: to,
      countries: countries,
      share: share as int,
      needsUpdate: needsUpdate,
      opens: opens,
      has: opens ? j.texts('has').toSet() : const {},
      line: opens ? j.text('line') : '',
      says: opens ? _sayings(j) : const {},
    );
  }

  static Map<String, List<String>> _sayings(Map<String, dynamic> j) {
    final says = <String, List<String>>{};
    if (j['says'] == null) return says;
    for (final s in j.objects('says')) {
      (says[s.text('round')] ??= []).add(s.text('text'));
    }
    return says;
  }

  /// The pack every سهرة plays from: the chosen one's own items come on top of
  /// it, and it stands in for a pack that is gone.
  static const baseId = 'base';

  /// All that a card may say. The [limits] are not for the base pack.
  static const limits = {'from', 'to', 'countries', 'share', 'app', 'access'};
  static const fields = {'id', 'name', 'emoji', 'art', 'state', 'has', 'line', 'says', ...limits};

  /// In the names of its files, and saved with every group: it never changes.
  final String id;
  final String name;
  final String emoji;

  /// A picture in place of the [emoji].
  final String? art;

  final PackState state;

  /// When it can be played. Before [from] a pack that is on isn't shown, and
  /// one that is soon is shown locked, and then opens by itself.
  final DateTime? from;
  final DateTime? to;

  /// Where it can be had («SA»). None: everywhere.
  final Set<String> countries;

  /// How many phones in a hundred get it.
  final int share;

  /// It is for newer versions of the app than this one.
  final bool needsUpdate;

  /// This version can play it, now or when its time comes: its questions have
  /// to be there.
  final bool opens;

  /// The kinds of content it has items of its own for (`ContentKind.file`).
  final Set<String> has;

  /// What سلّوم says when it is picked.
  final String line;

  /// What he says when he presents a round of it, by the kind of content that
  /// the round deals (`ContentKind.file`). Without any, he says the usual.
  final Map<String, List<String>> says;

  /// It can be played right now.
  bool get on => opens && isNowIn(from, to);

  /// It is on the setup screen right now, to play or to wait for.
  bool get shown => switch (state) {
    PackState.on => isNowIn(from, to),
    PackState.soon => isNowIn(null, to),
    PackState.hidden => false,
  };

  /// When it is going to open, if that is known.
  DateTime? get opensAt => opens && from != null && clock.now().isBefore(from!) ? from : null;

  bool isFor(Audience phone) => (countries.isEmpty || countries.contains(phone.country)) && phone.place(id) < share;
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

/// Every pack there is, for anyone.
final packCardsProvider = FutureProvider<List<ContentPack>>((ref) => loadPacks(ref.watch(contentProvider)));

/// The packs of this phone. The clock has a say in which of them can be played
/// and which are shown, so ask them that when it matters.
final packsProvider = FutureProvider<List<ContentPack>>((ref) async {
  final off = ref.watch(remoteProvider.select((r) => r.packsOff));
  final country = ref.watch(remoteProvider.select((r) => r.country)) ?? countryOfSettings;
  final cards = await ref.watch(packCardsProvider.future);
  final forSome = cards.any((p) => p.share < 100);
  final phone = Audience(lot: forSome ? await ref.watch(lotProvider.future) : 0, country: country);
  return [
    for (final p in cards)
      if (p.isFor(phone) && (p.id == ContentPack.baseId || !off.contains(p.id))) p,
  ];
});
