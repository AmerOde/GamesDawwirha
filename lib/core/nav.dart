import 'package:flutter/material.dart';

import 'sfx.dart';

Route<T> _route<T>(Widget screen) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 420),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  pageBuilder: (_, _, _) => screen,
  transitionsBuilder: (_, a, _, child) {
    final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(scale: Tween(begin: 1.08, end: 1.0).animate(curved), child: child),
    );
  },
);

/// Pushes a screen with a quick zoom-fade and a whoosh.
Future<T?> pushScreen<T>(BuildContext context, Widget screen) {
  Sfx.instance.play(Sound.whoosh);
  return Navigator.of(context).push(_route<T>(screen));
}

/// Replaces the current screen.
void replaceScreen(BuildContext context, Widget screen) {
  Sfx.instance.play(Sound.whoosh);
  Navigator.of(context).pushReplacement(_route(screen));
}

/// The same zoom-fade for views swapped inside one screen.
Widget zoomFadeTransition(Widget child, Animation<double> a) {
  final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
  return FadeTransition(
    opacity: curved,
    child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(curved), child: child),
  );
}
