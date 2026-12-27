import 'package:flutter/widgets.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/telemetry.dart';

/// Keeps the screen on while [child] is up. In a party nobody touches the
/// phone for minutes: they act, argue and think.
class KeepAwake extends StatefulWidget {
  const KeepAwake({super.key, required this.child});
  final Widget child;

  @override
  State<KeepAwake> createState() => _KeepAwakeState();
}

class _KeepAwakeState extends State<KeepAwake> with WidgetsBindingObserver {
  /// Two can overlap while one screen replaces another.
  static int _up = 0;
  static bool _reported = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_up++ == 0) _set(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (--_up == 0) _set(false);
    super.dispose();
  }

  /// Browsers let go of the screen whenever the tab is hidden.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _set(true);
  }

  static Future<void> _set(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e, st) {
      // The screen may sleep then; the game goes on.
      if (!_reported) Telemetry.error(e, st, where: 'keep awake');
      _reported = true;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
