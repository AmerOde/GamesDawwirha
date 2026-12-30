import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../content/release/content_bundle.dart';

/// Plays the recordings of the content, one at a time and from the beginning.
class ClipPlayer {
  AudioPlayer? _audio;

  /// Plays [clip], named as in the content files. One that came with a content
  /// release is played from there.
  Future<void> play(ContentBundle content, String clip) async {
    try {
      final a = _audio ??= AudioPlayer()..positionUpdater = null;
      await a.stop();
      final path = 'assets/$clip';
      await a.play(content.has(path) ? BytesSource(Uint8List.sublistView(await content.load(path)), mimeType: 'audio/mpeg') : AssetSource(clip));
    } catch (e) {
      debugPrint('clip $clip failed: $e');
    }
  }

  void stop() => _audio?.stop();
  void dispose() => _audio?.dispose();
}
