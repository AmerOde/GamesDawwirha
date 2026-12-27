import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import 'telemetry.dart';

/// Where the iPad share popover points from, on its glass. iPads require one
/// or the share sheet throws; phones ignore it.
Rect shareOrigin(BuildContext context) {
  final view = View.of(context), size = view.physicalSize / view.devicePixelRatio;
  return Rect.fromCenter(center: Offset(size.width / 2, size.height * .8), width: 1, height: 1);
}

/// Opens the phone's share sheet. [what] is the kind of thing shared, for
/// the counts: never the text itself.
Future<void> shareOut(String what, ShareParams params) async {
  Telemetry.event('share', {'content_type': what});
  await SharePlus.instance.share(params);
}
