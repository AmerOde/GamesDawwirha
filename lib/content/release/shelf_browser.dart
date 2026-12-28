import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart';

import 'shelf.dart';

Shelf openShelf(String name) => BrowserShelf(name);

/// The browser's cache. One that doesn't have it, or won't open it (a private
/// window), has the content for this visit only.
class BrowserShelf implements Shelf {
  BrowserShelf(this._name);
  final String _name;
  late final Future<Cache?> _cache = _open();
  final _visit = MemoryShelf();

  Future<Cache?> _open() async {
    try {
      return await window.caches.open(_name).toDart;
    } catch (e) {
      debugPrint('no cache: $e');
      return null;
    }
  }

  /// A cache keeps answers to addresses. This one is never asked for.
  JSString _address(String sha) => '/content-shelf/$sha'.toJS;

  @override
  Future<Uint8List?> read(String sha) async {
    final cache = await _cache;
    if (cache == null) return _visit.read(sha);
    final found = await cache.match(_address(sha)).toDart;
    return found == null ? null : (await found.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  Future<void> write(String sha, Uint8List bytes) async {
    final cache = await _cache;
    if (cache == null) return _visit.write(sha, bytes);
    await cache.put(_address(sha), Response(bytes.toJS)).toDart;
  }

  @override
  Future<void> keepOnly(Set<String> shas) async {
    final cache = await _cache;
    if (cache == null) return _visit.keepOnly(shas);
    for (final kept in (await cache.keys().toDart).toDart) {
      if (!shas.contains(kept.url.split('/').last)) await cache.delete(kept).toDart;
    }
  }
}
