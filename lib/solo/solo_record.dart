import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/items.dart';
import '../content/packs.dart';
import '../core/numbers.dart';
import '../core/saves.dart';
import '../core/telemetry.dart';
import '../game/models.dart';
import '../game/setup_providers.dart';
import 'rival.dart';
import 'solo_game.dart';

/// How the evenings against one of him went.
typedef Tally = ({int won, int lost, int drawn});

/// Everything there is between the player and سلّوم, and how they like to play
/// against him. Stays on this phone.
@immutable
class SoloRecord {
  const SoloRecord({
    this.me,
    this.tallies = const {},
    this.best = 0,
    this.quickest,
    this.traits = const {},
    this.against,
    this.length = SoloLength.normal,
    this.pack = ContentPack.baseId,
    this.off = const {},
  });

  /// Reads what it can: one of him or a round that this version does not have
  /// is left out.
  factory SoloRecord.fromJson(Map<String, dynamic> j) => SoloRecord(
    me: j['me'] as String?,
    tallies: {
      for (final MapEntry(:key, :value) in (j['tallies'] as Map<String, dynamic>? ?? const {}).entries)
        if ((RivalForm.values.asNameMap()[key], value) case (final form?, [final int won, final int lost, final int drawn]))
          form: (won: won, lost: lost, drawn: drawn),
    },
    best: j['best'] as int? ?? 0,
    quickest: j['quickest'] as int?,
    traits: {
      for (final MapEntry(:key, :value) in (j['traits'] as Map<String, dynamic>? ?? const {}).entries)
        if (PairItem.traits.containsKey(key)) key: value as int,
    },
    against: RivalForm.values.asNameMap()[j['against']],
    length: SoloLength.values.asNameMap()[j['length']] ?? SoloLength.normal,
    pack: j['pack'] as String? ?? ContentPack.baseId,
    off: {for (final name in (j['off'] as List? ?? const [])) ?SoloRound.values.asNameMap()[name]},
  );

  /// The name of whoever played last, for a phone with more than one.
  final String? me;
  final Map<RivalForm, Tally> tallies;

  /// The most points in one evening, and the quickest finger in milliseconds.
  final int best;
  final int? quickest;

  /// What he found out about the player, by how often they went for it.
  final Map<String, int> traits;

  /// The last choices: which of him, how long, which pack, and the rounds that
  /// are out.
  final RivalForm? against;
  final SoloLength length;
  final String pack;
  final Set<SoloRound> off;

  static const none = (won: 0, lost: 0, drawn: 0);
  Tally tally(RivalForm form) => tallies[form] ?? none;

  int get played => tallies.values.fold(0, (n, t) => n + t.won + t.lost + t.drawn);
  int get won => tallies.values.fold(0, (n, t) => n + t.won);

  bool isOpen(RivalForm form) => form.index == 0 || winsLeft(RivalForm.values[form.index - 1]) == 0;

  /// How often this one still has to be beaten until the next one comes.
  int winsLeft(RivalForm form) => max(0, SoloNumbers.winsToOpen - tally(form).won);

  /// The one to play against now: the last one, or a new one that has come.
  RivalForm get rival {
    final last = against ?? RivalForm.calm;
    return isOpen(last) ? last : RivalForm.values.lastWhere(isOpen);
  }

  SoloRecord copyWith({
    String? me,
    Map<RivalForm, Tally>? tallies,
    int? best,
    int? quickest,
    Map<String, int>? traits,
    RivalForm? against,
    SoloLength? length,
    String? pack,
    Set<SoloRound>? off,
  }) => SoloRecord(
    me: me ?? this.me,
    tallies: tallies ?? this.tallies,
    best: best ?? this.best,
    quickest: quickest ?? this.quickest,
    traits: traits ?? this.traits,
    against: against ?? this.against,
    length: length ?? this.length,
    pack: pack ?? this.pack,
    off: off ?? this.off,
  );

  /// After an evening that ended [mine] to [his]. When that brought the next of
  /// him, the next evening is against that one.
  SoloRecord finished(RivalForm form, {required int mine, required int his}) {
    final t = tally(form);
    final now = copyWith(
      tallies: {...tallies, form: (won: t.won + (mine > his ? 1 : 0), lost: t.lost + (mine < his ? 1 : 0), drawn: t.drawn + (mine == his ? 1 : 0))},
      best: max(best, mine),
    );
    return form.next != null && !isOpen(form.next!) && now.isOpen(form.next!) ? now.copyWith(against: form.next) : now;
  }

  /// The player went for [side] of a pair.
  SoloRecord learned(PairSide side) => copyWith(traits: {...traits, for (final t in side.traits) t: (traits[t] ?? 0) + 1});

  SoloRecord reacted(int ms) => quickest == null || ms < quickest! ? copyWith(quickest: ms) : this;

  Map<String, dynamic> toJson() => {
    'me': ?me,
    'tallies': {
      for (final MapEntry(key: form, value: t) in tallies.entries) form.name: [t.won, t.lost, t.drawn],
    },
    'best': best,
    'quickest': ?quickest,
    'traits': traits,
    'against': ?against?.name,
    'length': length.name,
    'pack': pack,
    'off': [for (final r in off) r.name],
  };
}

/// Keeps the [SoloRecord] on the phone.
class SoloStore {
  SoloStore(Saves saves) : _slot = SaveSlot(saves, Save.solo, parse: SoloRecord.fromJson, toJson: (r) => r.toJson());

  /// Nothing is written anywhere: for tests, or when storage is unavailable.
  SoloStore.memory() : this(const Saves.nowhere());

  static Future<SoloStore> load() async {
    try {
      return SoloStore(await Saves.open());
    } catch (e, st) {
      Telemetry.error(e, st, where: 'solo store');
      return SoloStore.memory();
    }
  }

  final SaveSlot<SoloRecord> _slot;
  late SoloRecord record = _slot.read() ?? const SoloRecord();

  void keep(SoloRecord now) {
    record = now;
    _slot.write(now);
  }
}

/// The saved record; main() loads it before the first screen.
final soloStoreProvider = Provider<SoloStore>((ref) => SoloStore.memory());

/// The record as it is now.
class SoloRecordController extends Notifier<SoloRecord> {
  @override
  SoloRecord build() => ref.watch(soloStoreProvider).record;

  void update(SoloRecord Function(SoloRecord) change) {
    state = change(state);
    ref.read(soloStoreProvider).keep(state);
  }
}

final soloRecordProvider = NotifierProvider<SoloRecordController, SoloRecord>(SoloRecordController.new);

/// Whoever of the names on this phone plays against him: the last one who did,
/// or the first. Null while there are none.
final soloMeProvider = Provider<Player?>((ref) {
  final roster = ref.watch(rosterProvider), last = ref.watch(soloRecordProvider.select((r) => r.me));
  return roster.where((p) => p.name == last).firstOrNull ?? roster.firstOrNull;
});
