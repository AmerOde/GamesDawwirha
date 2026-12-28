import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'saves.dart';

/// Sound effects and haptics in one place, so every screen feels the same.
enum Sound {
  tick,
  tickUrgent,
  flip,
  pop,
  correct,
  wrong,
  timeup,
  drumroll,
  win,
  whoosh,
  star1,
  star2,
  star3,
  streak,
  slam,
  levelUp,

  /// The vote count of مين فينا and the newspaper it ends in.
  spot,
  paper,
  heart,
  news,
  stamp,
  shutter,

  /// عجلة الحكم: a peg gets past the pointer, and the scroll rolls out.
  peg,
  scroll,

  /// الثأر: the lightning strikes between the two.
  thunder,

  /// The wheel closes over the screen and opens again.
  wipe,
}

class Sfx {
  Sfx._();
  static final instance = Sfx._();

  /// Sound off, kept between launches. Haptics still play.
  final mutedNotifier = ValueNotifier<bool>(false);
  bool get muted => mutedNotifier.value;

  Future<void> setMuted(bool on) async {
    mutedNotifier.value = on;
    try {
      await (await Saves.open()).keepFlag(Save.muted, on);
    } catch (_) {}
  }

  final _players = <Sound, AudioPlayer>{};

  /// The game mixes with whatever is playing and never steals the audio focus.
  /// Its sounds are marked as a game's, so `Music` can ask the phone whether
  /// someone else has music on.
  static final context = () {
    final mixed = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();
    return mixed.copy(
      android: mixed.android.copy(usageType: AndroidUsageType.game, contentType: AndroidContentType.sonification),
    );
  }();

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
    Sound.spot: 'spot',
    Sound.paper: 'paper',
    Sound.heart: 'heart',
    Sound.news: 'news',
    Sound.stamp: 'stamp',
    Sound.shutter: 'shutter',
    Sound.peg: 'peg',
    Sound.scroll: 'scroll',
    Sound.thunder: 'thunder',
    Sound.wipe: 'wipe',
  };

  Future<void> init() async {
    try {
      mutedNotifier.value = (await Saves.open()).flag(Save.muted) ?? false;
    } catch (_) {}
    if (!kIsWeb) await AudioPlayer.global.setAudioContext(context);
    await Future.wait(
      Sound.values.map((s) async {
        // Nobody looks at how far a sound is. The library would ask the phone
        // for it on every frame, and never stop for one with low latency.
        final p = AudioPlayer()..positionUpdater = null;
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
