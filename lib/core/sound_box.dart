import 'package:flutter/foundation.dart';

import 'sound_box_phone.dart' if (dart.library.js_interop) 'sound_box_browser.dart' as here;

/// What the short sounds of the game come out of, each by the name of its
/// file in assets/sfx/.
abstract interface class SoundBox {
  /// It can be played from then on.
  Future<void> load(String file);

  /// From its beginning, also when it is still heard.
  void play(String file);
  void stop(String file);
}

/// The one of this phone, or of this browser. While the game is [muted] nobody
/// plays anything on it.
SoundBox openSoundBox(ValueListenable<bool> muted) => here.openSoundBox(muted);
