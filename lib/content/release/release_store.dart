import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/saves.dart';
import '../../core/telemetry.dart';
import '../../core/version.dart';
import 'release.dart';

/// Which releases are on the `Shelf`: the one that is played, and the one
/// before it in case we go back.
class ReleaseStore {
  ReleaseStore(Saves saves) : _slot = SaveSlot(saves, Save.content, parse: _Kept.fromJson, toJson: (k) => k.toJson());

  /// Keeps nothing: for tests, or when there is no storage.
  ReleaseStore.memory() : this(const Saves.nowhere());

  static Future<ReleaseStore> load() async {
    try {
      return ReleaseStore(await Saves.open());
    } catch (e, st) {
      Telemetry.error(e, st, where: 'release store');
      return ReleaseStore.memory();
    }
  }

  final SaveSlot<_Kept> _slot;
  late _Kept _kept = _slot.read() ?? const _Kept(0, []);

  /// The number of the release that was played last; 0 for the app's own content.
  int get inUse => _kept.inUse;

  /// The release [number] as it came.
  Release? about(int number) => [
    for (final (release, _) in _kept.releases)
      if (release.number == number) release,
  ].firstOrNull;

  /// The release [number], when this very version of the app has tried it out:
  /// another one may read some things differently.
  Release? operator [](int number) => [
    for (final (release, by) in _kept.releases)
      if (release.number == number && by == appVersion && release.playsHere) release,
  ].firstOrNull;

  /// All the files that are still needed.
  Set<String> get files => {for (final (release, _) in _kept.releases) ...release.files.values};

  /// [release] is on the shelf, and was tried out.
  void add(Release release) => _keep(_kept.inUse, [
    (release, appVersion),
    for (final kept in _kept.releases)
      if (kept.$1.number != release.number) kept,
  ]);

  /// The release [number] is played from now on.
  void use(int number) {
    final before = _kept.inUse;
    _keep(number, [
      for (final kept in _kept.releases)
        if (kept.$1.number == number || kept.$1.number == before) kept,
    ]);
  }

  void _keep(int inUse, List<(Release, String)> releases) {
    _kept = _Kept(inUse, releases);
    _slot.write(_kept);
  }
}

class _Kept {
  const _Kept(this.inUse, this.releases);

  factory _Kept.fromJson(Map<String, dynamic> j) =>
      _Kept(j['inUse'] as int, [for (final r in (j['releases'] as List).cast<Map<String, dynamic>>()) (Release.fromJson(r), r['by'] as String)]);

  final int inUse;

  /// Each with the version of the app that tried it out.
  final List<(Release, String by)> releases;

  Map<String, dynamic> toJson() => {
    'inUse': inUse,
    'releases': [
      for (final (release, by) in releases) {...release.toJson(), 'by': by},
    ],
  };
}

/// What the phone has; main() loads it before the first screen.
final releaseStoreProvider = Provider<ReleaseStore>((ref) => ReleaseStore.memory());
