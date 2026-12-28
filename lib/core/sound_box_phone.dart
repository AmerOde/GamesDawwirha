import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_box.dart';

SoundBox openSoundBox(ValueListenable<bool> muted) => PhoneSounds();

/// A player for each sound, always ready to start.
class PhoneSounds implements SoundBox {
  final _players = <String, AudioPlayer>{};

  @override
  Future<void> load(String file) async {
    // Nobody looks at how far a sound is. The library would ask the phone
    // for it on every frame, and never stop for one with low latency.
    final p = AudioPlayer()..positionUpdater = null;
    await p.setPlayerMode(PlayerMode.lowLatency);
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setSource(AssetSource('sfx/$file.wav'));
    _players[file] = p;
  }

  @override
  void play(String file) {
    final p = _players[file];
    if (p == null) return;
    // Fire and forget: a missed effect must never break the game.
    () async {
      try {
        await p.stop();
        await p.resume();
      } catch (e) {
        debugPrint('sfx $file failed: $e');
      }
    }();
  }

  @override
  void stop(String file) => _players[file]?.stop();
}
