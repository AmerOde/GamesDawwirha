import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../content/release/shelf.dart';
import '../core/emoji.dart';
import '../core/firebase_start.dart';
import '../core/opening.dart';
import '../core/remote_control.dart';
import '../core/remote_firebase.dart';
import '../core/saves.dart';
import '../core/sfx.dart';
import '../core/telemetry.dart';
import 'desk.dart';
import 'desk_firebase.dart';
import 'page.dart';
import 'workbench.dart';

/// The content page, a web app of its own beside the game:
/// `flutter build web -t lib/admin/main.dart --base-href /admin/`
/// (docs/release-guide.md says how it goes up).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The game that is tried out here must not touch what its owner has played in
  // this same browser.
  Saves.onlyForNow();
  FirebaseStart.enabled = true;
  final box = ProviderContainer(overrides: [deskProvider.overrideWithValue(FirebaseDesk()), pageShelfProvider.overrideWithValue(openShelf('content_page'))]);
  unawaited(box.read(remoteProvider.notifier).follow(FirebaseStart.emulator.isEmpty ? FirebaseRemote(every: const Duration(minutes: 1)) : EmulatedRemote()));
  unawaited(loadEmoji());
  // For the game too.
  Sfx.instance.init().catchError((Object e, StackTrace st) => Telemetry.error(e, st, where: 'sound init'));
  runApp(UncontrolledProviderScope(container: box, child: const ContentPage()));
  WidgetsBinding.instance.addPostFrameCallback((_) => Opening.begin());
}
