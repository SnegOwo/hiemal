package com.sneg.hiemal

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTimestamp
import android.media.AudioTrack
import android.os.Build
import kotlin.concurrent.thread
import kotlin.math.max

/**
 * Loops the calm part of the year's song without a gap, and goes over to the
 * whole song when told. [sound] is one after the other, equally long, in 16 bit
 * stereo: see lib/util/year_song.dart.
 */
class YearMusic(context: Context, private val sound: ByteArray, private val rate: Int) {
    private val frames = sound.size / 8
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var focus: AudioFocusRequest? = null
    private var player: Thread? = null

    @Volatile private var playing = false
    @Volatile private var whole = false
    /** Where in the output the song started; -1 while it is the calm part. */
    @Volatile private var songFrom = -1L
    @Volatile private var heard: () -> Long = { 0L }

    /** False when somebody else's music is on: theirs goes first. */
    fun play(force: Boolean): Boolean {
        if (playing) return true
        if (!force && audio.isMusicActive) return false
        if (!takeFocus()) return false
        // The last one may still be fading out.
        player?.join(400)
        playing = true
        player = thread(name = "year-music") { run() }
        return true
    }

    fun stop() {
        if (!playing) return
        playing = false
        if (Build.VERSION.SDK_INT >= 26) focus?.let(audio::abandonAudioFocusRequest)
    }

    fun whole(on: Boolean) {
        whole = on
    }

    /** Seconds of the song that came out of the speaker, or -1. */
    fun at(): Double {
        val from = songFrom
        if (!playing || from < 0) return -1.0
        val passed = heard() - from
        return if (passed < 0) -1.0 else passed.toDouble() / rate % (frames.toDouble() / rate)
    }

    private fun takeFocus(): Boolean {
        if (Build.VERSION.SDK_INT < 26) return true
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(ATTRIBUTES)
            .setOnAudioFocusChangeListener { change -> if (change < 0) stop() }
            .build()
        focus = request
        return audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    private fun run() {
        val room = max(AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_STEREO, AudioFormat.ENCODING_PCM_16BIT), rate / 10 * 4)
        val track = AudioTrack(
            ATTRIBUTES,
            AudioFormat.Builder()
                .setSampleRate(rate)
                .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .build(),
            room, AudioTrack.MODE_STREAM, AudioManager.AUDIO_SESSION_ID_GENERATE,
        )
        if (track.state != AudioTrack.STATE_INITIALIZED) {
            playing = false
            track.release()
            return
        }
        songFrom = -1
        val stamp = AudioTimestamp()
        heard = {
            // What left the speaker, not what was handed over: phones differ a lot.
            if (track.getTimestamp(stamp) && stamp.framePosition > 0) {
                stamp.framePosition + (System.nanoTime() - stamp.nanoTime) * rate / 1_000_000_000L
            } else {
                track.playbackHeadPosition.toLong() and 0xffffffffL
            }
        }
        val chunk = ShortArray(rate / 50 * 2)
        var written = 0L
        var calmAt = 0
        var songAt = 0
        // 0 is silence or the calm part, 1 is all there or the song.
        var volume = 0f
        var blend = 0f
        try {
            track.play()
            while (playing || volume > 0f) {
                if (whole && songFrom < 0) {
                    songFrom = written
                    songAt = 0
                }
                for (i in chunk.indices step 2) {
                    volume = (volume + if (playing) 1f / (rate * 1.2f) else -1f / (rate * .2f)).coerceIn(0f, 1f)
                    // In at once, so the first note is not lost; out slowly.
                    blend = (blend + if (whole) 1f / (rate * .03f) else -1f / (rate * .6f)).coerceIn(0f, 1f)
                    for (side in 0..1) {
                        val mixed = sample(calmAt, side) * (1 - blend) + sample(frames + songAt, side) * blend
                        chunk[i + side] = (mixed * volume).toInt().toShort()
                    }
                    calmAt = (calmAt + 1) % frames
                    songAt = (songAt + 1) % frames
                }
                if (!whole && blend == 0f) songFrom = -1
                if (track.write(chunk, 0, chunk.size) < 0) break
                written += chunk.size / 2
            }
        } finally {
            playing = false
            heard = { 0L }
            track.release()
        }
    }

    private fun sample(frame: Int, side: Int): Int {
        val at = frame * 4 + side * 2
        return (sound[at].toInt() and 0xff) or (sound[at + 1].toInt() shl 8)
    }

    private companion object {
        val ATTRIBUTES: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }
}
