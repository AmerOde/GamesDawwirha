import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/release/content_control.dart';
import '../content/release/release.dart';

/// Who is signed in on the content page.
@immutable
class Someone {
  const Someone({required this.uid, required this.name, required this.owner});
  final String uid;
  final String name;

  /// Whether the console says they may put content out (`admins/<uid>`).
  final bool owner;
}

/// A release that went out.
@immutable
class Published {
  const Published(this.release, {this.note = '', this.at});
  final Release release;

  /// What was new, for the owner to remember.
  final String note;
  final DateTime? at;
}

/// Where content goes out from, and only its owner can. What a call throws is
/// a [DeskTrouble] whenever there is something to say about it.
abstract interface class Desk implements ReleaseSource {
  /// Now, and each time it changes. Null while nobody is signed in.
  Stream<Someone?> get someone;

  Future<void> signIn();
  Future<void> signOut();

  /// The last ones, newest first.
  Future<List<Published>> releases();

  /// Puts a file there for the releases to come, unless it is there already.
  Future<void> upload(String sha, Uint8List bytes, {required bool isText});

  /// Puts [release] out. All its files have to be there by then.
  Future<void> publish(Release release, {required Map<String, String> texts, required String note});
}

/// Something that didn't work, said to the owner.
class DeskTrouble implements Exception {
  const DeskTrouble(this.message);
  final String message;

  @override
  String toString() => message;
}

final deskProvider = Provider<Desk>((ref) => throw UnimplementedError());
