import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

/// Replaces the current screen without anything to see: something covers it.
void swapScreen(BuildContext context, Widget screen) =>
    Navigator.of(context).pushReplacement(PageRouteBuilder<void>(transitionDuration: Duration.zero, pageBuilder: (_, _, _) => screen));

/// Replaces the current screen.
void replaceScreen(BuildContext context, Widget screen) {
  Sfx.instance.play(Sound.whoosh);
  Navigator.of(context).pushReplacement(_route(screen));
}

/// Knows whether the players are at the first screen with nothing open over it,
/// so nobody is in the middle of anything.
class HomeWatch extends NavigatorObserver {
  /// Back to true a moment after the last screen was left, when that one is
  /// out of sight.
  final atHome = ValueNotifier(true);
  Timer? _soon;

  void _look() {
    _soon?.cancel();
    if (navigator?.canPop() ?? false) {
      atHome.value = false;
    } else if (!atHome.value) {
      _soon = Timer(const Duration(seconds: 1), () => atHome.value = true);
    }
  }

  void dispose() {
    _soon?.cancel();
    atHome.dispose();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _look();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _look();
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _look();
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _look();
}

final homeWatchProvider = Provider<HomeWatch>((ref) {
  final watch = HomeWatch();
  ref.onDispose(watch.dispose);
  return watch;
});

/// The same zoom-fade for views swapped inside one screen.
Widget zoomFadeTransition(Widget child, Animation<double> a) {
  final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
  return FadeTransition(
    opacity: curved,
    child: ScaleTransition(scale: Tween(begin: 1.06, end: 1.0).animate(curved), child: child),
  );
}
