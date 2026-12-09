import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Sound effects and haptics in one place, so every screen feels the same.
enum Sound { tick, tickUrgent, flip, pop, correct, wrong, timeup, drumroll, win, whoosh }

class Sfx {
  Sfx._();
  static final instance = Sfx._();

  bool muted = false;
  final _players = <Sound, AudioPlayer>{};

  static const _files = {
    Sound.tick: 'tick',
    Sound.tickUrgent: 'tick_urgent',
    Sound.flip: 'flip',
    Sound.pop: 'pop',
    Sound.correct: 'correct',
    Sound.wrong: 'wrong',
    Sound.timeup: 'timeup',
    Sound.drumroll: 'drumroll',
    Sound.win: 'win',
    Sound.whoosh: 'whoosh',
  };

  Future<void> init() async {
    // Effects should mix with whatever is playing, never steal audio focus.
    if (!kIsWeb) {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
    }
    await Future.wait(
      Sound.values.map((s) async {
        final p = AudioPlayer();
        if (!kIsWeb) await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setSource(AssetSource('sfx/${_files[s]}.wav'));
        _players[s] = p;
      }),
    );
  }

  void play(Sound s) {
    if (muted) return;
    final p = _players[s];
    if (p == null) return;
    // Fire and forget: a missed effect must never break the game.
    () async {
      try {
        await p.stop();
        await p.resume();
      } catch (e) {
        debugPrint('sfx $s failed: $e');
      }
    }();
  }

  void stop(Sound s) => _players[s]?.stop();

  // Haptics ------------------------------------------------------------
  void tap() => HapticFeedback.selectionClick();
  void light() => HapticFeedback.lightImpact();
  void medium() => HapticFeedback.mediumImpact();
  void heavy() => HapticFeedback.heavyImpact();
}
