import 'package:flutter/foundation.dart';

import 'shelf_files.dart' if (dart.library.js_interop) 'shelf_browser.dart' as here;

/// Where a phone keeps the files of the releases it has, each by its `shaOf`.
abstract interface class Shelf {
  /// Null when it isn't there.
  Future<Uint8List?> read(String sha);

  Future<void> write(String sha, Uint8List bytes);

  /// Throws all the others away.
  Future<void> keepOnly(Set<String> shas);
}

/// The one of this phone, or of this browser.
Shelf openShelf([String name = 'content']) => here.openShelf(name);

/// One that is empty again at the next launch.
class MemoryShelf implements Shelf {
  final files = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String sha) async => files[sha];

  @override
  Future<void> write(String sha, Uint8List bytes) async => files[sha] = bytes;

  @override
  Future<void> keepOnly(Set<String> shas) async => files.removeWhere((sha, _) => !shas.contains(sha));
}
