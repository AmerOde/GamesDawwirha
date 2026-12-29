import 'dart:async';

import 'package:majlis/widgets/still_paint.dart';

/// Before each file of tests: what stays as it is becomes a picture in them,
/// as it does in a browser. On a phone it is drawn, which asks for less.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  StillPaint.on = true;
  await testMain();
}
