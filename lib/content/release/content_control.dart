import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nav.dart';
import '../../core/remote_control.dart';
import '../../core/telemetry.dart';
import 'content_bundle.dart';
import 'release.dart';
import 'release_store.dart';
import 'shelf.dart';

/// Where releases come from.
abstract interface class ReleaseSource {
  /// The release [number], with those of its texts that came along (by their
  /// [shaOf]). Null when there is no such release.
  Future<(Release, Map<String, String> texts)?> release(int number);

  /// What is in the file [sha]. Null when there is no such file.
  Future<Uint8List?> file(String sha);
}

/// This phone's shelf; main() has the real one.
final shelfProvider = Provider<Shelf>((ref) => MemoryShelf());

/// A release to try out whatever the console says («?release=7» after the
/// address of the web version). Nothing of it is kept.
final triedReleaseProvider = Provider<int?>((ref) => null);

/// The content the game plays with: what the console's `content_release` says,
/// or 0 for the app's own.
///
/// It starts from what the phone has, and main() has it [follow] the console. A
/// new release is brought in whole and tried out first, and it takes over only
/// while nobody is playing. Whatever goes wrong on the way, the game goes on
/// with what it has.
class ContentController extends Notifier<ContentBundle> {
  ReleaseSource? _source;
  late Future<void> Function(AssetBundle) _rehearse;

  /// Ready, and waiting for everyone to be back at the home screen.
  ContentBundle? _next;

  /// The release that can't be played here, until another one is asked for.
  int? _refused;

  bool _busy = false;
  Timer? _again;

  static const _firstWait = Duration(minutes: 1), _longestWait = Duration(hours: 1);
  Duration _wait = _firstWait;

  ReleaseStore get _store => ref.read(releaseStoreProvider);
  Shelf get _shelf => ref.read(shelfProvider);
  int get _wanted => ref.read(triedReleaseProvider) ?? ref.read(remoteProvider).release;

  /// Whether the release that is asked for can't be played here.
  bool get refused => _refused == _wanted;

  @override
  ContentBundle build() {
    ref.onDispose(() => _again?.cancel());
    return _kept(_wanted) ?? _kept(_store.inUse) ?? ContentBundle.own();
  }

  /// The release [number], when nobody has to be asked for it.
  ContentBundle? _kept(int number) {
    if (number == 0) return ContentBundle.own();
    final release = _store[number];
    return release == null ? null : ContentBundle(release, _shelf);
  }

  /// Keeps up with the console from now on. [rehearse] reads all the content
  /// there is in a bundle, and fails when the game couldn't play with it.
  Future<void> follow(ReleaseSource source, {required Future<void> Function(AssetBundle) rehearse}) async {
    _source = source;
    _rehearse = rehearse;
    final atHome = ref.read(homeWatchProvider).atHome..addListener(_takeTurn);
    final life = AppLifecycleListener(onResume: _look);
    ref.onDispose(() {
      atHome.removeListener(_takeTurn);
      life.dispose();
    });
    ref.listen(remoteProvider.select((r) => r.release), (_, _) => _look());
    await _look();
  }

  /// Gets the release that is asked for, unless it is there already.
  Future<void> _look() async {
    if (_busy) return;
    _busy = true;
    _again?.cancel();
    try {
      while (ref.mounted) {
        await _tidy();
        if (!ref.mounted) return;
        final wanted = _wanted;
        if (wanted == state.number) _next = null;
        if (wanted == state.number || wanted == _next?.number || wanted == _refused) return;
        try {
          final ready = await _get(wanted);
          if (!ref.mounted) return;
          if (wanted == _wanted) _next = ready;
          _wait = _firstWait;
          _takeTurn();
        } on _NoAnswer catch (e) {
          debugPrint('release $wanted: $e');
          if (!ref.mounted) return;
          _again = Timer(_wait, _look);
          _wait = _wait * 2 > _longestWait ? _longestWait : _wait * 2;
          return;
        } catch (e, st) {
          // One for another version of the app is nothing to hear about.
          if (e is! _NotForUs) Telemetry.error(e, st, where: 'release $wanted');
          if (!ref.mounted) return;
          _refused = wanted;
          ref.notifyListeners();
        }
      }
    } finally {
      _busy = false;
    }
  }

  /// Notes down what is played now, and lets go of what nobody needs any more.
  Future<void> _tidy() async {
    await state.whole; // Until then its number may be wrong.
    if (!ref.mounted || state.number == _store.inUse) return;
    _store.use(state.number);
    try {
      await _shelf.keepOnly(_store.files);
    } catch (e, st) {
      Telemetry.error(e, st, where: 'content shelf');
    }
  }

  /// The release [number], whole on the shelf, and found to play.
  Future<ContentBundle> _get(int number) async {
    final kept = _kept(number);
    if (kept != null && await kept.whole) return kept;
    final (release, texts) = switch (_store.about(number)) {
      final known? => (known, const <String, String>{}),
      null => await _ask((from) => from.release(number)) ?? (throw StateError('there is no such release')),
    };
    if (!release.playsHere) throw const _NotForUs();
    for (final MapEntry(key: path, value: sha) in release.files.entries) {
      if (await _shelf.read(sha) case final bytes? when shaOf(bytes) == sha) continue;
      final text = texts[sha];
      final bytes = text != null ? utf8.encode(text) : await _own(path, sha) ?? await _ask((from) => from.file(sha));
      if (bytes == null) throw StateError('$path is missing');
      if (shaOf(bytes) != sha) throw StateError('$path is not what it should be');
      await _shelf.write(sha, bytes);
    }
    final bundle = ContentBundle(release, _shelf);
    if (!await bundle.whole) throw StateError('it does not stay on the phone');
    await _rehearse(bundle);
    _store.add(release);
    return bundle;
  }

  /// The app's own file [path], when that is the same one.
  Future<Uint8List?> _own(String path, String sha) async {
    try {
      final bytes = packed(path, Uint8List.sublistView(await rootBundle.load(path)));
      return shaOf(bytes) == sha ? bytes : null;
    } catch (_) {
      return null; // The app doesn't have it.
    }
  }

  Future<T> _ask<T>(Future<T> Function(ReleaseSource from) question) async {
    try {
      return await question(_source!);
    } on FormatException {
      rethrow; // That was an answer, and not a good one.
    } on Exception catch (e) {
      throw _NoAnswer(e);
    }
  }

  /// The new content takes over, if everyone is home.
  void _takeTurn() {
    final next = _next;
    if (next == null || !ref.read(homeWatchProvider).atHome.value) return;
    _next = null;
    state = next;
    Telemetry.event('content_release', {'number': next.number});
    unawaited(_look());
  }
}

/// Nobody could be asked: no signal, most of the time. Later, then.
class _NoAnswer implements Exception {
  const _NoAnswer(this.why);
  final Exception why;

  @override
  String toString() => 'no answer ($why)';
}

/// A release for newer versions of the app than this one.
class _NotForUs implements Exception {
  const _NotForUs();
}

final contentProvider = NotifierProvider<ContentController, ContentBundle>(ContentController.new);
