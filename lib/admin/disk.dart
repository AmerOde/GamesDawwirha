import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'disk_none.dart' if (dart.library.js_interop) 'disk_browser.dart' as here;

/// The computer the content page is open on.
abstract interface class Disk {
  /// The files its owner picks, each by its name. None when they change their
  /// mind.
  Future<List<(String name, Uint8List bytes)>> pick();

  /// Puts a file among the downloads.
  void save(String name, Uint8List bytes);
}

final diskProvider = Provider<Disk>((ref) => here.openDisk());
