import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'shelf.dart';

Shelf openShelf(String name) => FileShelf(() async => Directory('${(await getApplicationSupportDirectory()).path}/$name'));

/// A folder of files.
class FileShelf implements Shelf {
  FileShelf(this._where);
  final Future<Directory> Function() _where;

  Future<Directory> _folder() async => (await _where()).create(recursive: true);

  @override
  Future<Uint8List?> read(String sha) async {
    final file = File('${(await _folder()).path}/$sha');
    return await file.exists() ? file.readAsBytes() : null;
  }

  /// Under another name until all of it is written, in case the phone dies
  /// half way.
  @override
  Future<void> write(String sha, Uint8List bytes) async {
    final path = '${(await _folder()).path}/$sha';
    await (await File('$path.part').writeAsBytes(bytes, flush: true)).rename(path);
  }

  @override
  Future<void> keepOnly(Set<String> shas) async {
    await for (final file in (await _folder()).list()) {
      if (!shas.contains(file.uri.pathSegments.last)) await file.delete();
    }
  }
}
