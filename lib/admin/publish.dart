import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/release/rehearse.dart';
import '../content/release/release.dart';
import 'changes.dart';
import 'content.dart';
import 'desk.dart';
import 'workbench.dart';

/// How the last publishing went, or is going.
class Publishing {
  const Publishing({this.done = 0, this.all = 0, this.busy = false, this.number, this.trouble});

  /// How many files are there, out of those that had to be brought.
  final int done;
  final int all;
  final bool busy;

  /// The release that came out of it.
  final int? number;

  /// What went wrong.
  final Object? trouble;
}

/// Puts the draft out as the next release. That alone changes nothing for
/// anyone: the console says which release people play.
class PublishController extends Notifier<Publishing> {
  /// What a file may weigh: a place in Firestore has a megabyte.
  static const _most = 1000000;

  /// How much of what is new comes along in the release itself.
  static const _along = 600000;

  @override
  Publishing build() => const Publishing();

  Future<void> publish(String note) async {
    if (state.busy) return;
    state = const Publishing(busy: true);
    try {
      state = Publishing(number: await _publish(note));
    } catch (e) {
      state = Publishing(trouble: e);
    }
  }

  Future<int> _publish(String note) async {
    final desk = ref.read(deskProvider), shelf = ref.read(pageShelfProvider);
    final bundle = ref.read(draftBundleProvider)!, content = bundle.content;
    final (_, used) = ref.read(checkProvider);
    final live = await ref.read(liveProvider.future);
    await rehearse(bundle);

    // The files of a release that went out are there already.
    final before = await desk.releases();
    final there = {for (final p in before) ...p.release.files.values};
    final number = (before.firstOrNull?.release.number ?? 0) + 1;

    final files = <String, String>{}, missing = <String, String>{};
    Future<void> pack(String path) async {
      final known = content.assets[path];
      if (known != null && there.contains(known)) {
        files[path] = known;
        return;
      }
      final bytes = packed(path, Uint8List.sublistView(await bundle.load(path))), sha = shaOf(bytes);
      if (bytes.length > _most) throw DeskTrouble('$path كبير كثير: ${bytes.length ~/ 1000}KB، والحد ${_most ~/ 1000}KB');
      files[path] = sha;
      if (there.contains(sha)) return;
      await shelf.write(sha, bytes);
      missing[sha] = path;
    }

    for (final path in [for (final name in content.files.keys) '$contentFolder$name', ...used]) {
      await pack(path);
    }
    await _bring(missing, (sha, path) async => desk.upload(sha, (await shelf.read(sha))!, isText: path.endsWith('.json')));

    final release = Release(number: number, app: content.app, files: files);
    await desk.publish(release, texts: _newTexts(live, content), note: note);
    ref.invalidate(publishedProvider);
    ref
        .read(draftProvider.notifier)
        .start(Content.opened(number: number, app: content.app, files: content.files, assets: {for (final path in used) path: files[path]!}));
    return number;
  }

  /// Six at a time.
  Future<void> _bring(Map<String, String> missing, Future<void> Function(String sha, String path) upload) async {
    final left = missing.entries.toList(), all = left.length;
    var done = 0;
    state = Publishing(busy: true, all: all);
    Future<void> some() async {
      while (left.isNotEmpty) {
        final MapEntry(key: sha, value: path) = left.removeLast();
        await upload(sha, path);
        state = Publishing(busy: true, all: all, done: ++done);
      }
    }

    await Future.wait([for (var i = 0; i < 6; i++) some()]);
  }

  /// Most phones have what is live now. What is new since then comes along in
  /// the release, so that is all they have to read. The rest they ask for.
  Map<String, String> _newTexts(Content live, Content content) {
    var room = _along;
    return {
      for (final MapEntry(key: name, value: file) in content.files.entries)
        if (jsonEncode(file) case final text when text != jsonEncode(live.files[name]))
          if (utf8.encode(text) case final bytes when (room -= bytes.length) >= 0) shaOf(bytes): text,
    };
  }
}

final publishProvider = NotifierProvider<PublishController, Publishing>(PublishController.new);

/// What the draft has that the app's own files don't, by their places: to put
/// it on GitHub too, for the next version of the app.
final newForAppProvider = FutureProvider.autoDispose<List<String>>(retry: (_, _) => null, (ref) async {
  final content = ref.watch(draftProvider.select((d) => d?.content));
  if (content == null) return const [];
  final own = await ref.watch(contentOfProvider(0).future), paths = await ref.watch(ownPathsProvider.future);
  Future<bool> isNew(String path, String sha) async => !paths.contains(path) || shaOf(Uint8List.sublistView(await rootBundle.load(path))) != sha;
  final looks = content.assets.entries.toList();
  final news = await Future.wait([for (final MapEntry(key: path, value: sha) in looks) isNew(path, sha)]);
  return [
    for (final c in changesBetween(own, content))
      if (content.files.containsKey(c.file)) '$contentFolder${c.file}',
    for (final (i, MapEntry(key: path)) in looks.indexed)
      if (news[i]) path,
  ];
});
