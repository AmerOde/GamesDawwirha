import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sound effects and haptics in one place, so every screen feels the same.
enum Sound { tick, tickUrgent, flip, pop, correct, wrong, timeup, drumroll, win, whoosh, star1, star2, star3, streak, slam, levelUp }

class Sfx {
  Sfx._();
  static final instance = Sfx._();

  /// Sound off, kept between launches. Haptics still play.
  final mutedNotifier = ValueNotifier<bool>(false);
  bool get muted => mutedNotifier.value;
  static const _mutedKey = 'sfx.muted';

  Future<void> setMuted(bool on) async {
    mutedNotifier.value = on;
    try {
      (await SharedPreferences.getInstance()).setBool(_mutedKey, on);
    } catch (_) {}
  }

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
    Sound.star1: 'star1',
    Sound.star2: 'star2',
    Sound.star3: 'star3',
    Sound.streak: 'streak',
    Sound.slam: 'slam',
    Sound.levelUp: 'levelup',
  };

  Future<void> init() async {
    try {
      mutedNotifier.value = (await SharedPreferences.getInstance()).getBool(_mutedKey) ?? false;
    } catch (_) {}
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
