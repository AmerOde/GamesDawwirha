import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/saves.dart';
import '../core/telemetry.dart';

/// What decides whether this phone gets a pack that is not for everyone. None
/// of it leaves the phone.
@immutable
class Audience {
  const Audience({required this.lot, this.country});

  /// The number this phone drew.
  final int lot;

  /// Where it is, «SA». Null when nobody knows.
  final String? country;

  /// The place of this phone in the line for [what], from 0 to 99. Every pack
  /// has a line of its own, so it isn't always the same phones that get things
  /// first. And nobody moves in it, so a growing share only adds phones.
  int place(String what) {
    final bytes = sha256.convert(utf8.encode('$lot $what')).bytes;
    return (bytes[0] * 256 + bytes[1]) % 100;
  }
}

/// The country in the phone's own settings.
String? get countryOfSettings => WidgetsBinding.instance.platformDispatcher.locale.countryCode;

/// The number this phone draws the first time it needs one, and keeps.
final lotProvider = FutureProvider<int>((ref) async {
  var saves = const Saves.nowhere();
  try {
    saves = await Saves.open();
  } catch (e, st) {
    Telemetry.error(e, st, where: 'lot');
  }
  final slot = SaveSlot(saves, Save.lot, parse: (j) => j['lot'] as int, toJson: (lot) => {'lot': lot});
  final kept = slot.read();
  if (kept != null) return kept;
  final drawn = Random().nextInt(1 << 30);
  await slot.write(drawn);
  return drawn;
});
