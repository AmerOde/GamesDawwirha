import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart';

import 'sound_box.dart';

SoundBox openSoundBox(ValueListenable<bool> muted) {
  try {
    return BrowserSounds(muted);
  } catch (e) {
    debugPrint('no sound here: $e');
    return const _Silence();
  }
}

/// All the sounds through one audio context.
///
/// With a player for each, as on phones, every sound has a context of its own.
/// Each of them is up to half a second late the first time, and then keeps
/// working until the page is closed: all of them together took a sixth of a
/// processor, to be silent.
class BrowserSounds implements SoundBox {
  BrowserSounds(ValueListenable<bool> muted) {
    // On an iPhone with its ringer off nothing would be heard, unless the page
    // says that it is there to be listened to.
    final session = window.navigator['audioSession'];
    if (session.isA<JSObject>()) (session as JSObject)['type'] = 'playback'.toJS;
    // A page may not make a sound before someone touched it, and an iPhone
    // takes that back when a call comes in. So every touch asks for it.
    final wake = ((Event _) => _awake || muted.value ? null : _wake().ignore()).toJS;
    for (final touch in const ['touchend', 'click', 'keydown']) {
      document.addEventListener(touch, wake, AddEventListenerOptions(capture: true, passive: true));
    }
    // While nobody listens it lets go of the phone: the music of another app
    // may go on.
    muted.addListener(() => muted.value ? _sleep() : _wake().ignore());
    document.addEventListener('visibilitychange', ((Event _) => document.hidden ? _sleep() : null).toJS);
  }

  final _context = AudioContext();
  final _sounds = <String, AudioBuffer>{};
  final _heard = <String, AudioBufferSourceNode>{};

  bool get _awake => _context.state == 'running';
  Future<void> _wake() => _context.resume().toDart;
  void _sleep() => _context.suspend().toDart.ignore();

  @override
  Future<void> load(String file) async {
    final bytes = await rootBundle.load('assets/sfx/$file.wav');
    // The browser takes the bytes away: they have to be a copy.
    final own = Uint8List.fromList(Uint8List.sublistView(bytes));
    _sounds[file] = await _context.decodeAudioData(own.buffer.toJS).toDart;
  }

  @override
  void play(String file) {
    if (!_sounds.containsKey(file)) return;
    if (_awake) return _start(file);
    final asked = Stopwatch()..start();
    unawaited(
      _wake().then(
        // What was asked for long before the first touch is over by then.
        (_) => asked.elapsedMilliseconds < 600 ? _start(file) : null,
        onError: (Object e) => debugPrint('sfx $file: $e'),
      ),
    );
  }

  /// A missed effect must never break the game.
  void _start(String file) {
    stop(file);
    try {
      _heard[file] = _context.createBufferSource()
        ..buffer = _sounds[file]
        ..connect(_context.destination)
        ..start();
    } catch (e) {
      debugPrint('sfx $file failed: $e');
    }
  }

  @override
  void stop(String file) => _heard.remove(file)?.stop();
}

/// For a browser that has no such thing.
class _Silence implements SoundBox {
  const _Silence();

  @override
  Future<void> load(String file) async {}
  @override
  void play(String file) {}
  @override
  void stop(String file) {}
}
