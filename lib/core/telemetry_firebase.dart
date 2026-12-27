import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ads.dart';
import 'firebase_start.dart';
import 'telemetry.dart';

/// Sends [Telemetry] to Firebase: crash reports to Crashlytics, counts to
/// Analytics. Phones only: Crashlytics has no web version, and the web build
/// counts nothing.
class FirebaseTelemetry implements TelemetrySink {
  @override
  void error(Object error, StackTrace? stack, {required bool fatal, String? where}) =>
      FirebaseCrashlytics.instance.recordError(error, stack, reason: where, fatal: fatal, printDetails: false).ignore();

  @override
  void event(String name, Map<String, Object> params) => FirebaseAnalytics.instance.logEvent(name: name, parameters: values(params)).ignore();

  /// Analytics takes words and numbers only: yes and no go as 1 and 0.
  @visibleForTesting
  static Map<String, Object>? values(Map<String, Object> params) =>
      params.isEmpty ? null : {for (final MapEntry(:key, :value) in params.entries) key: value is bool ? (value ? 1 : 0) : value};

  static bool get supported =>
      !kIsWeb && !kDebugMode && FirebaseStart.enabled && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
}

/// «إحصائيات الاستخدام»: whether this phone sends crash reports and counts.
///
/// The native side starts switched off (see AndroidManifest.xml and
/// Info.plist), so nothing leaves the phone before this has decided. It is on
/// from the start, except where the law asks for consent first (Europe):
/// there it stays off until the player turns it on.
class UsageStats {
  UsageStats._();

  static const _key = 'stats_v1';

  /// Null until decided: on platforms without reports, and before [start].
  static final on = ValueNotifier<bool?>(null);

  static Future<void> start() async {
    if (!FirebaseTelemetry.supported) return;
    final chosen = (await SharedPreferences.getInstance()).getBool(_key);
    await _apply(chosen ?? await Ads.instance.noConsentNeeded);
  }

  /// The player's own choice, from the settings screen.
  static Future<void> choose(bool yes) async {
    await (await SharedPreferences.getInstance()).setBool(_key, yes);
    await _apply(yes);
  }

  static Future<void> _apply(bool yes) async {
    on.value = yes;
    if (!yes) Telemetry.unplug();
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(yes);
    await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(yes);
    if (yes) Telemetry.plug(FirebaseTelemetry());
  }
}
