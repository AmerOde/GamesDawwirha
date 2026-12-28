import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/check/content_check.dart';
import '../content/release/content_bundle.dart';
import '../content/release/obtain.dart';
import '../content/release/release.dart';
import '../content/release/shelf.dart';
import '../core/remote_control.dart';
import '../core/telemetry.dart';
import 'changes.dart';
import 'content.dart';
import 'desk.dart';

/// Where the content files are in the app.
const contentFolder = 'assets/content/';

/// The draft, and the files that are not the app's own, kept in this browser.
final pageShelfProvider = Provider<Shelf>((ref) => MemoryShelf());

final someoneProvider = StreamProvider<Someone?>(retry: (_, _) => null, (ref) => ref.watch(deskProvider).someone);

/// The places of all the files this build of the app has.
final ownPathsProvider = FutureProvider<Set<String>>((ref) async => (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets().toSet());

final _ownProvider = FutureProvider<Content>((ref) async {
  final paths = [
    for (final path in await ref.watch(ownPathsProvider.future))
      if (path.startsWith(contentFolder) && path.endsWith('.json')) path,
  ]..sort();
  final texts = await Future.wait([for (final path in paths) rootBundle.loadString(path, cache: false)]);
  return Content.opened(files: {for (final (i, path) in paths.indexed) path.substring(contentFolder.length): jsonDecode(texts[i]) as Json});
});

/// The content with this number, opened: a release, or 0 for the app's own.
final contentOfProvider = FutureProvider.family<Content, int>(retry: (_, _) => null, (ref, number) async {
  if (number == 0) return ref.watch(_ownProvider.future);
  final desk = ref.watch(deskProvider), shelf = ref.watch(pageShelfProvider);
  final (release, texts) = await desk.release(number) ?? (throw DeskTrouble('ما في إصدار رقمه $number'));
  final files = [
    for (final path in release.files.keys)
      if (path.startsWith(contentFolder)) path,
  ];
  final bytes = await Future.wait([for (final path in files) obtain(path, release.files[path]!, shelf: shelf, texts: texts, ask: desk.file)]);
  return Content.opened(
    number: number,
    app: release.app,
    files: {for (final (i, path) in files.indexed) path.substring(contentFolder.length): openFile(utf8.decode(bytes[i]))},
    assets: {...release.files}..removeWhere((path, _) => path.startsWith(contentFolder)),
  );
});

/// The number people play with now, by the console.
final liveNumberProvider = Provider<int>((ref) => ref.watch(remoteProvider.select((r) => r.release)));

/// What people play with now.
final liveProvider = FutureProvider<Content>(retry: (_, _) => null, (ref) => ref.watch(contentOfProvider(ref.watch(liveNumberProvider)).future));

/// The last releases, newest first.
final publishedProvider = FutureProvider<List<Published>>(retry: (_, _) => null, (ref) => ref.watch(deskProvider).releases());

/// What the owner is working on.
class Draft {
  const Draft(this.content, {this.turn = 0, this.before = const []});
  final Content content;

  /// Goes up when what is on the screen has to be read again: something else
  /// than typing changed it.
  final int turn;

  /// What it was, one step after the other.
  final List<Content> before;
}

/// The draft. It is there again the next time this browser opens the page.
class DraftController extends Notifier<Draft?> {
  static const _name = 'draft', _steps = 200;

  /// The field that is being typed in.
  String? _typing;
  Timer? _soon;

  Shelf get _shelf => ref.read(pageShelfProvider);

  @override
  Draft? build() {
    ref.onDispose(() => _soon?.cancel());
    return null;
  }

  /// Takes up the draft that was left here, or starts one from [live]. One that
  /// nothing was changed in isn't worth keeping, unless it is of a release that
  /// people are still to get.
  Future<void> open(Content live) async {
    if (state != null) return;
    Content? left;
    try {
      if (await _shelf.read(_name) case final bytes?) left = Content.fromJson(jsonDecode(utf8.decode(bytes)) as Json);
      if (left != null && left.number <= live.number && left.isUntouched) left = null;
      await _shelf.keepOnly({_name, ...?left?.assets.values, ...live.assets.values});
    } catch (e, st) {
      Telemetry.error(e, st, where: 'draft');
    }
    state = Draft(left ?? live);
  }

  /// Leaves it, and starts over from [from].
  void start(Content from) => _put(Draft(from, turn: _turn + 1));

  /// Makes one change. With [typing], the name of a text field, all that is
  /// typed there in a row is one step.
  void change(Content Function(Content now) how, {String? typing}) {
    final now = state!, more = typing != null && typing == _typing;
    _put(
      Draft(
        how(now.content),
        turn: typing == null ? _turn + 1 : _turn,
        before: more ? now.before : [...now.before.skip(max(0, now.before.length - _steps + 1)), now.content],
      ),
    );
    _typing = typing;
  }

  /// With [file] under this [name], or without it.
  void setFile(String name, Json? file, {String? typing}) =>
      change(typing: typing, (now) => now.copyWith(files: file == null ? ({...now.files}..remove(name)) : {...now.files, name: file}));

  /// With this picture or sound at [path].
  Future<void> bring(String path, Uint8List bytes) async {
    final sha = shaOf(bytes);
    await _shelf.write(sha, bytes);
    change((now) => now.copyWith(assets: {...now.assets, path: sha}));
  }

  void undo() {
    final before = state!.before;
    if (before.isNotEmpty) _put(Draft(before.last, turn: _turn + 1, before: before.sublist(0, before.length - 1)));
  }

  int get _turn => state?.turn ?? 0;

  void _put(Draft draft) {
    _typing = null;
    state = draft;
    _soon?.cancel();
    _soon = Timer(const Duration(seconds: 1), _keep);
  }

  Future<void> _keep() async {
    try {
      await _shelf.write(_name, utf8.encode(jsonEncode(state!.content.toJson())));
    } catch (e, st) {
      Telemetry.error(e, st, where: 'keep draft');
    }
  }
}

final draftProvider = NotifierProvider<DraftController, Draft?>(DraftController.new);

final _contentProvider = Provider<Content?>((ref) => ref.watch(draftProvider.select((d) => d?.content)));

/// What the checker says about the draft, and which pictures and sounds the
/// draft makes use of.
final checkProvider = Provider<(List<Mistake> mistakes, Set<String> used)>((ref) {
  final content = ref.watch(_contentProvider), own = ref.watch(ownPathsProvider).value;
  if (content == null || own == null) return const ([], {});
  final used = <String>{};
  final mistakes = checkContent(
    content.files,
    hasAsset: (path) {
      final there = content.assets.containsKey(path) || own.contains(path);
      if (there) used.add(path);
      return there;
    },
  );
  return (mistakes, used);
});

/// What the draft has that people don't have now, or the other way round.
final changesProvider = Provider<List<FileChanges>>((ref) {
  final content = ref.watch(_contentProvider), live = ref.watch(liveProvider).value;
  return content == null || live == null ? const [] : changesBetween(live, content);
});

/// The pictures and sounds of the draft that are new to people. (A release
/// names also those that are the app's own.)
final newLooksProvider = Provider<List<String>>((ref) {
  final content = ref.watch(_contentProvider), live = ref.watch(liveProvider).value, own = ref.watch(ownPathsProvider).value;
  if (content == null || live == null || own == null) return const [];
  bool isNew(String path) => live.assets.containsKey(path) || !own.contains(path) || content.start == live.start;
  return [
    for (final MapEntry(key: path, value: sha) in content.assets.entries)
      if (live.assets[path] != sha && isNew(path)) path,
  ];
});

final cautionsProvider = Provider<List<String>>((ref) {
  final content = ref.watch(_contentProvider), live = ref.watch(liveProvider).value;
  final newest = ref.watch(publishedProvider).value?.firstOrNull?.release.number ?? 0;
  return content == null || live == null ? const [] : cautions(live, content, clock.now(), newest: newest).toList();
});

/// Whether the draft is just what it was started from.
final untouchedProvider = Provider<bool>((ref) => ref.watch(_contentProvider)?.isUntouched ?? true);

/// The picture or the sound at [path] in the draft.
final lookProvider = FutureProvider.family<Uint8List, String>(retry: (_, _) => null, (ref, path) async {
  final sha = ref.watch(_contentProvider.select((c) => c?.assets[path]));
  if (sha == null) return Uint8List.sublistView(await rootBundle.load(path));
  return obtain(path, sha, shelf: ref.watch(pageShelfProvider), ask: ref.watch(deskProvider).file);
});

/// A [Content] the way the game reads it.
class OpenBundle extends ContentBundle {
  OpenBundle(this.content, {required this.shelf, required this.ask}) : super.own();
  final Content content;
  final Shelf shelf;
  final Future<Uint8List?> Function(String sha) ask;

  @override
  bool has(String path) => content.assets.containsKey(path);

  @override
  Future<ByteData> load(String key) async {
    final file = key.startsWith(contentFolder) ? content.files[key.substring(contentFolder.length)] : null;
    if (file != null) return ByteData.sublistView(utf8.encode(jsonEncode(file)));
    final sha = content.assets[key];
    return sha == null ? rootBundle.load(key) : ByteData.sublistView(await obtain(key, sha, shelf: shelf, ask: ask));
  }
}

/// The draft as the game reads it.
final draftBundleProvider = Provider<OpenBundle?>((ref) {
  final content = ref.watch(_contentProvider);
  return content == null ? null : OpenBundle(content, shelf: ref.watch(pageShelfProvider), ask: ref.watch(deskProvider).file);
});
