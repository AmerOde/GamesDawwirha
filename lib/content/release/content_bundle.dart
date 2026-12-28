import 'package:flutter/services.dart';

import '../../core/telemetry.dart';
import 'release.dart';
import 'shelf.dart';

/// The files the game plays with, read like the app's own: those of a
/// [release] in their places, and the app's for everything else.
class ContentBundle extends CachingAssetBundle {
  /// The app as it was built.
  ContentBundle.own() : release = null, _shelf = null;

  ContentBundle(Release this.release, Shelf this._shelf);

  final Release? release;
  final Shelf? _shelf;

  bool _broken = false;

  /// The number of the release that is played, or 0 for the app's own content.
  int get number => _broken ? 0 : release?.number ?? 0;

  /// Whether the file [path] is not the app's.
  bool has(String path) => !_broken && (release?.files.containsKey(path) ?? false);

  /// Whether the phone has all of the release, as it was written. It is played
  /// whole or not at all: without one of its files, the app's own content is.
  late final Future<bool> whole = _check();

  Future<bool> _check() async {
    for (final MapEntry(key: path, value: sha) in {...?release?.files}.entries) {
      Object? wrong;
      try {
        final bytes = await _shelf!.read(sha);
        if (bytes == null) wrong = 'gone';
        if (bytes != null && shaOf(bytes) != sha) wrong = 'damaged';
      } catch (e) {
        wrong = e;
      }
      if (wrong == null) continue;
      _broken = true;
      Telemetry.error(StateError('$path: $wrong'), StackTrace.current, where: 'release ${release!.number} on the phone');
      return false;
    }
    return true;
  }

  @override
  Future<ByteData> load(String key) async {
    final sha = release?.files[key];
    if (sha != null && await whole) {
      final bytes = await _shelf!.read(sha);
      if (bytes != null) return ByteData.sublistView(bytes);
    }
    return rootBundle.load(key);
  }

  /// The app has a quicker way to its own pictures.
  @override
  Future<ImmutableBuffer> loadBuffer(String key) => has(key) ? super.loadBuffer(key) : rootBundle.loadBuffer(key);
}
