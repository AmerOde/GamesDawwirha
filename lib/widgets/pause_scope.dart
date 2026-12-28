import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/host/salloum.dart';
import '../features/rounds/round_widgets.dart';
import 'big_button.dart';
import 'game_icon.dart';
import 'show_title.dart';

/// A running clock that can stand still for a while and then go on.
abstract interface class Pausable {
  bool get running;
  void hold();
  void release();
}

/// For the [State] of a widget with a clock: puts it under the [PauseScope]
/// above it, if there is one.
mixin PausableState<T extends StatefulWidget> on State<T> implements Pausable {
  PauseScopeState? _scope;

  @override
  void initState() {
    super.initState();
    _scope = PauseScope.maybeOf(context)?.._clocks.add(this);
  }

  @override
  void dispose() {
    _scope?._clocks.remove(this);
    _scope?._held.remove(this);
    super.dispose();
  }
}

/// Stops every clock under it when the game leaves the screen: a call, another
/// app, the phone locked. Back in the game a veil covers the question until
/// someone taps «كمّلوا», as whoever picks the phone up may not be ready.
class PauseScope extends StatefulWidget {
  const PauseScope({super.key, required this.child});
  final Widget child;

  static PauseScopeState? maybeOf(BuildContext context) => context.findAncestorStateOfType<PauseScopeState>();

  @override
  State<PauseScope> createState() => PauseScopeState();
}

class PauseScopeState extends State<PauseScope> {
  final _clocks = <Pausable>{};
  final _held = <Pausable>{};
  late final AppLifecycleListener _life;
  bool _veiled = false;

  /// Something covers the game: tilting the phone is not meant for it.
  bool get paused => _veiled || _held.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        if (_hold()) setState(() => _veiled = true);
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  /// Stops what is running. Whether anything is (still) stopped.
  bool _hold() {
    for (final c in _clocks.where((c) => c.running).toList()) {
      c.hold();
      _held.add(c);
    }
    return _held.isNotEmpty;
  }

  void _release() {
    final held = [..._held];
    _held.clear();
    for (final c in held) {
      c.release();
    }
  }

  /// Keeps the clocks still while [f] runs: a question over the game.
  Future<R> during<R>(Future<R> Function() f) async {
    _hold();
    try {
      return await f();
    } finally {
      if (mounted && !_veiled) _release();
    }
  }

  void _goOn() {
    setState(() => _veiled = false);
    _release();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_veiled) _Veil(onGoOn: _goOn),
      ],
    );
  }
}

class _Veil extends StatelessWidget {
  const _Veil({required this.onGoOn});
  final VoidCallback onGoOn;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.nightTop.withValues(alpha: .97),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              const Spacer(),
              const GameIcon(emoji: '⏸', asset: GameArt.hourglass, size: 96),
              const SizedBox(height: 10),
              const ShowTitle('وقّفنا الوقت', size: 48),
              const SizedBox(height: 26),
              const HostRow(mood: HostMood.happy, line: 'وين رحتوا؟ 😄 إذا جاهزين، نكمّل من وين ما وقفنا'),
              const Spacer(),
              BigButton(label: 'كمّلوا', icon: Icons.play_arrow_rounded, onPressed: onGoOn),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
