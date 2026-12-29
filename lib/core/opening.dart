import 'dart:async';

import 'package:flutter/foundation.dart';

import 'opening_phone.dart' if (dart.library.js_interop) 'opening_browser.dart' as here;

/// The first seconds in a browser, where every file comes over the net. The
/// page (web/index.html) shows the lights of the wheel until the home has all
/// that its entrance shows, and what nobody misses in it waits until then.
abstract final class Opening {
  static final _over = Completer<void>();

  /// The entrance has begun. On a phone nothing waits for it.
  static Future<void> get begun => kIsWeb ? _over.future.timeout(const Duration(seconds: 10), onTimeout: () {}) : Future.value();

  static void begin() {
    if (_over.isCompleted) return;
    _over.complete();
    here.begin();
  }
}
