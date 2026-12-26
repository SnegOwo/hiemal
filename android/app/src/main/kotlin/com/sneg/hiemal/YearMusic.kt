package com.sneg.hiemal

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.io.File
import java.io.FileNotFoundException
import kotlin.math.sin

/**
 * The song of a year: its beginning, and its chorus the moment it is asked for.
 * Two players of the same file, so that the chorus is never waited for.
 * Making one takes a while and can be done anywhere; the rest is for the main
 * thread.
 */
class YearMusic(
    private val context: Context,
    asset: String,
    chorusSeconds: Double,
    private val beatSeconds: Double,
) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val main = Handler(Looper.getMainLooper())
    private val chorusAt = (chorusSeconds * 1000).toLong().coerceAtLeast(0)
    private var focus: AudioFocusRequest? = null
    private val opening = open(asset)
    private val chorus = open(asset).also(::rewind)
    private var playing = false
    private var whole = false
    private var released = false
    private var quick = false
    private val loud = mutableMapOf(opening to 0f, chorus to 0f)

    private fun open(asset: String): MediaPlayer = MediaPlayer().apply {
        setAudioAttributes(ATTRIBUTES)
        val key = "flutter_assets/$asset"
        try {
            context.assets.openFd(key).use { setDataSource(it.fileDescriptor, it.startOffset, it.length) }
        } catch (e: FileNotFoundException) {
            // Packed: some kinds of file can't be played from inside of the app.
            val copy = File(context.cacheDir, "year_song_${asset.substringAfterLast('/')}")
            context.assets.open(key).use { from -> copy.outputStream().use(from::copyTo) }
            setDataSource(copy.path)
        }
        isLooping = true
        setVolume(0f, 0f)
        prepare()
    }

    private fun rewind(player: MediaPlayer) {
        if (Build.VERSION.SDK_INT >= 26) player.seekTo(chorusAt, MediaPlayer.SEEK_CLOSEST)
        else player.seekTo(chorusAt.toInt())
    }

    /** False when somebody else's music is on: theirs goes first. */
    fun play(force: Boolean): Boolean {
        if (playing) return true
        if (released || (!force && audio.isMusicActive)) return false
        if (!takeFocus()) return false
        playing = true
        fade()
        return true
    }

    fun stop() {
        if (!playing) return
        playing = false
        if (Build.VERSION.SDK_INT >= 26) focus?.let(audio::abandonAudioFocusRequest)
        fade()
    }

    fun whole(on: Boolean) {
        if (on == whole) return
        whole = on
        main.removeCallbacks(onBeat)
        if (!playing) return
        if (on) main.postDelayed(onBeat, untilBeat()) else fade()
    }

    private val onBeat = Runnable { if (playing) fade() }

    /** Both parts are the same song: started on a beat, they are never apart. */
    private fun untilBeat(): Long {
        val since = (opening.currentPosition - chorusAt) / 1000.0
        val part = ((since % beatSeconds) + beatSeconds) % beatSeconds
        return ((beatSeconds - part) * 1000).toLong()
    }

    /** The song from [seconds] on, for who wants to play along. */
    fun from(seconds: Double, started: () -> Unit) {
        if (!playing) return started()
        main.removeCallbacks(onBeat)
        chorus.pause()
        loud[chorus] = 0f
        chorus.setVolume(0f, 0f)
        quick = true
        chorus.setOnSeekCompleteListener {
            chorus.setOnSeekCompleteListener(null)
            whole = true
            if (playing) fade()
            started()
        }
        val at = (seconds.coerceAtLeast(0.0) * 1000).toLong()
        if (Build.VERSION.SDK_INT >= 26) chorus.seekTo(at, MediaPlayer.SEEK_CLOSEST)
        else chorus.seekTo(at.toInt())
    }

    /** Seconds into the file that are heard right now, or -1. */
    fun at(): Double {
        if (!playing || !whole || !chorus.isPlaying) return -1.0
        val stamp = chorus.timestamp ?: return chorus.currentPosition / 1000.0
        val since = (System.nanoTime() - stamp.anchorSystemNanoTime) / 1e9
        return stamp.anchorMediaTimeUs / 1e6 + since * stamp.mediaClockRate
    }

    fun release() {
        released = true
        stop()
        main.postDelayed({
            main.removeCallbacks(step)
            main.removeCallbacks(onBeat)
            opening.release()
            chorus.release()
        }, 600)
    }

    private val step = object : Runnable {
        override fun run() {
            var busy = false
            for (player in listOf(opening, chorus)) {
                val wanted = if (playing && (player === chorus) == whole) 1f else 0f
                val now = loud.getValue(player)
                if (now == wanted) continue
                // The chorus is there at once. Everything else takes its time.
                val change = when {
                    wanted == 0f -> if (playing) -.016f else -.05f
                    player === chorus -> if (quick) .1f else .02f
                    else -> .016f
                }
                val next = (now + change).coerceIn(0f, 1f)
                loud[player] = next
                // Equally loud all the way through, to an ear.
                val heard = sin(next * Math.PI / 2).toFloat()
                player.setVolume(heard, heard)
                if (next == 0f) {
                    player.pause()
                    // Back for the next time, unless the app was only left.
                    if (playing && player === chorus) rewind(player)
                } else if (next != wanted) {
                    busy = true
                }
                if (next == 0f && next != wanted) busy = true
            }
            if (busy) main.postDelayed(this, 20) else quick = false
        }
    }

    private fun fade() {
        val now = if (whole) chorus else opening
        if (playing && !now.isPlaying) now.start()
        main.removeCallbacks(step)
        step.run()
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

    private companion object {
        val ATTRIBUTES: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }
}
