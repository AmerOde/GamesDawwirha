package com.majlisgame.majlis

import android.media.AudioAttributes
import android.media.AudioManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dawwirha/sound").setMethodCallHandler { call, result ->
            if (call.method == "othersPlay") result.success(othersPlay()) else result.notImplemented()
        }
    }

    /**
     * Whether another app has music on, so the game's own stays silent (lib/core/music.dart).
     * The game's sounds are marked as a game's, which tells them apart.
     */
    private fun othersPlay(): Boolean {
        val audio = getSystemService(AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return audio.isMusicActive
        return audio.activePlaybackConfigurations.any { it.audioAttributes.usage == AudioAttributes.USAGE_MEDIA }
    }
}
