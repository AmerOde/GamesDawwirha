import 'package:flutter/widgets.dart';

/// Where the iPad share popover points from. iPads require one or the share
/// sheet throws; phones ignore it.
Rect shareOrigin(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return Rect.fromCenter(center: Offset(size.width / 2, size.height * .8), width: 1, height: 1);
}
