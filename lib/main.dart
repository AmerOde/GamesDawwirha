import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ads/ads.dart';
import 'content/release/content_control.dart';
import 'content/release/rehearse.dart';
import 'content/release/release_store.dart';
import 'content/release/releases_firestore.dart';
import 'content/release/shelf.dart';
import 'core/emoji.dart';
import 'core/firebase_start.dart';
import 'core/music.dart';
import 'core/nav.dart';
import 'core/opening.dart';
import 'core/remote_control.dart';
import 'core/remote_firebase.dart';
import 'core/sfx.dart';
import 'core/telemetry.dart';
import 'core/telemetry_firebase.dart';
import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'game/party_store.dart';
import 'online/online_setup.dart';
import 'solo/solo_record.dart';
import 'widgets/fit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _catchErrors();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light));
  // In a browser all this comes over the net: first what the home shows, then
  // the emoji, for the first word سلّوم says, then the sounds.
  final emoji = Opening.begun.then((_) => loadEmoji());
  // Load sounds in the background: the first frame never waits on audio.
  // Without them the game plays silently.
  Sfx.instance
      .init(after: emoji.timeout(const Duration(seconds: 12), onTimeout: () {}))
      .catchError((Object e, StackTrace st) => Telemetry.error(e, st, where: 'sound init'));
  unawaited(Music.instance.init());
  LicenseRegistry.addLicense(_fontLicenses);
  final (party, solo, remote, releases) = await (PartyStore.load(), SoloStore.load(), RemoteStore.load(), ReleaseStore.load()).wait;
  final tried = kIsWeb ? int.tryParse(Uri.base.queryParameters['release'] ?? '') : null;
  final box = ProviderContainer(
    observers: [_LoadWatch()],
    overrides: [
      partyStoreProvider.overrideWithValue(party),
      soloStoreProvider.overrideWithValue(solo),
      remoteStoreProvider.overrideWithValue(remote),
      // What is only being tried out leaves nothing behind.
      if (tried != null)
        triedReleaseProvider.overrideWithValue(tried)
      else ...[
        releaseStoreProvider.overrideWithValue(releases),
        shelfProvider.overrideWithValue(openShelf()),
      ],
    ],
  );
  box.listen(remoteProvider, fireImmediately: true, (_, now) => Ads.instance.remote = now);
  FirebaseStart.enabled = true;
  unawaited(Opening.begun.then((_) => _startFirebase(box)));
  runApp(UncontrolledProviderScope(container: box, child: const DawwerhaApp()));
  // Ads load after the first frame and never hold the game up.
  unawaited(Ads.instance.init());
}

/// Firebase is for online rooms, crash reports and what changes without an
/// update; everything else plays without it. Those that need it try again
/// themselves if this fails.
Future<void> _startFirebase(ProviderContainer box) async {
  unawaited(box.read(remoteProvider.notifier).follow(FirebaseStart.emulator.isEmpty ? FirebaseRemote() : EmulatedRemote()));
  unawaited(box.read(contentProvider.notifier).follow(FirestoreReleases(), rehearse: rehearse));
  try {
    await FirebaseStart.ready();
    await UsageStats.start();
  } catch (e, st) {
    Telemetry.error(e, st, where: 'firebase start');
  }
  await closeLeftRoom();
}

/// The fonts' license asks to come along with them.
Stream<LicenseEntry> _fontLicenses() async* {
  for (final font in ['Lalezar', 'Tajawal', 'Emoji']) {
    yield LicenseEntryWithLineBreaks([font], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
  }
}

/// Reports what could not be loaded: a content file, a save. The library tries
/// some of them again by itself, and one report is enough.
final class _LoadWatch extends ProviderObserver {
  final _told = <Object>{};

  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) {
    if (_told.add(context.provider)) Telemetry.error(error, stackTrace, where: 'load ${context.provider}');
  }
}

/// Errors nothing else caught: reported, and shown as a friendly patch
/// instead of a grey box.
void _catchErrors() {
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    if (!d.silent) Telemetry.error(d.exception, d.stack, fatal: true, where: d.context?.toDescription());
  };
  PlatformDispatcher.instance.onError = (e, st) {
    Telemetry.error(e, st, fatal: true);
    return true;
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => Container(
      color: AppColors.nightMid,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: const Text('صار شي غلط هنا 🙈 ارجع وجرّب مرة ثانية', style: AppText.body, textAlign: TextAlign.center, textDirection: TextDirection.rtl),
    );
  }
}

class DawwerhaApp extends ConsumerWidget {
  const DawwerhaApp({super.key, this.home = const HomeScreen()});

  /// What it opens with. Tests open other screens in the same app.
  final Widget home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'دوّرها',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      // Arabic everywhere: this also makes every layout right-to-left.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      navigatorObservers: [ref.watch(homeWatchProvider)],
      builder: (_, screens) => FitPhone(child: screens!),
      home: home,
    );
  }
}
