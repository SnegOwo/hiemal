package com.sneg.hiemal

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import java.io.IOException

/** Sounds of a second or two, over whatever is playing. */
class ShortSounds(private val context: Context) {
    private val pool = SoundPool.Builder()
        .setMaxStreams(6)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()
    private val sounds = mutableMapOf<String, Int>()

    /** Ahead of time: what isn't loaded yet stays quiet. */
    fun load(asset: String) {
        if (asset in sounds) return
        try {
            context.assets.openFd("flutter_assets/$asset").use { sounds[asset] = pool.load(it, 1) }
        } catch (e: IOException) {
            sounds[asset] = 0
        }
    }

    fun play(asset: String, volume: Float) {
        val sound = sounds[asset] ?: return
        if (sound != 0) pool.play(sound, volume, volume, 1, 0, 1f)
    }
}
