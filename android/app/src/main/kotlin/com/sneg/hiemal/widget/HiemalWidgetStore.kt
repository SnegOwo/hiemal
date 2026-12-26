package com.sneg.hiemal.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Local snapshot + poster cache shared with the two home-screen widgets. */
object HiemalWidgetStore {
    private const val PREFS = "hiemal_widgets"
    private const val KEY_SNAPSHOT = "snapshot"
    private const val POSTER_DIR = "widget_posters_v4"
    private val LEGACY_POSTER_DIRS = listOf("widget_posters", "widget_posters_v2", "widget_posters_v3")
    private const val POSTER_WIDTH = 400
    private const val POSTER_HEIGHT = 600

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun readSnapshot(context: Context): String? =
        prefs(context).getString(KEY_SNAPSHOT, null)

    fun posterFile(context: Context, id: String): File =
        File(File(context.filesDir, POSTER_DIR), "$id.jpg")

    fun hasPoster(context: Context, id: String): Boolean =
        posterFile(context, id).isFile

    fun decodePoster(context: Context, id: String?): Bitmap? {
        if (id.isNullOrBlank()) return null
        // Right after an update the new cache is empty until the app syncs.
        val file = posterFile(context, id).takeIf { it.isFile }
            ?: File(File(context.filesDir, "widget_posters_v3"), "$id.png")
        if (!file.isFile) return null
        return try {
            BitmapFactory.decodeFile(file.absolutePath)
        } catch (_: Exception) {
            null
        }
    }

    // --- the favourite, designed in the app -----------------------------------

    private const val KEY_FAVOURITE = "favourite"
    private const val PHOTO_SIDE = 1100

    fun favourite(context: Context): JSONObject? =
        prefs(context).getString(KEY_FAVOURITE, null)?.let {
            try {
                JSONObject(it)
            } catch (_: Exception) {
                null
            }
        }

    /** [name] is "poster" or "photo". */
    fun favouriteImage(context: Context, name: String): Bitmap? {
        val file = File(File(context.filesDir, "widget_favourite"), "$name.jpg")
        return if (file.isFile) BitmapFactory.decodeFile(file.absolutePath) else null
    }

    fun saveFavourite(context: Context, design: String, poster: ByteArray?, photo: ByteArray?) {
        val dir = File(context.filesDir, "widget_favourite").apply { mkdirs() }
        for ((name, bytes) in listOf("poster" to poster, "photo" to photo)) {
            if (bytes == null) continue
            val wide = if (name == "photo") PHOTO_SIDE else POSTER_WIDTH
            val high = if (name == "photo") PHOTO_SIDE else POSTER_HEIGHT
            val scaled = decodeScaled(bytes, wide, high) ?: continue
            FileOutputStream(File(dir, "$name.jpg")).use { out ->
                scaled.compress(Bitmap.CompressFormat.JPEG, 90, out)
            }
            scaled.recycle()
        }
        prefs(context).edit().putString(KEY_FAVOURITE, design).apply()
    }

    /**
     * Stores the JSON snapshot and writes any new poster bytes. Files for
     * titles no longer in the snapshot are pruned so storage stays tiny.
     */
    fun save(context: Context, snapshot: String, posters: Map<String, Any?>?) {
        // v4: larger, square-cornered. The drawing rounds them itself.
        LEGACY_POSTER_DIRS.forEach { name ->
            val legacy = File(context.filesDir, name)
            if (legacy.isDirectory) legacy.deleteRecursively()
        }
        val dir = File(context.filesDir, POSTER_DIR).apply { mkdirs() }
        posters?.forEach { (id, raw) ->
            val bytes = raw as? ByteArray ?: return@forEach
            if (id.isBlank()) return@forEach
            try {
                val scaled = decodeScaled(bytes) ?: return@forEach
                FileOutputStream(File(dir, "$id.jpg")).use { out ->
                    scaled.compress(Bitmap.CompressFormat.JPEG, 90, out)
                }
                scaled.recycle()
            } catch (_: Exception) {
                // A failed poster must never block the text snapshot.
            }
        }
        val keep = referencedPosterIds(snapshot)
        dir.listFiles()?.forEach { file ->
            val id = file.nameWithoutExtension
            if (id !in keep) file.delete()
        }
        prefs(context).edit().putString(KEY_SNAPSHOT, snapshot).apply()
    }

    private fun referencedPosterIds(snapshot: String): Set<String> {
        val ids = mutableSetOf<String>()
        try {
            val root = JSONObject(snapshot)
            for (arrayName in listOf("items", "upcoming")) {
                val array = root.optJSONArray(arrayName) ?: continue
                for (i in 0 until array.length()) {
                    val item = array.optJSONObject(i) ?: continue
                    val id = item.optString("posterId", "")
                    if (id.isNotBlank()) ids.add(id)
                }
            }
        } catch (_: Exception) {
        }
        return ids
    }

    private fun decodeScaled(
        bytes: ByteArray,
        maxWidth: Int = POSTER_WIDTH,
        maxHeight: Int = POSTER_HEIGHT,
    ): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= maxWidth &&
            bounds.outHeight / (sample * 2) >= maxHeight
        ) {
            sample *= 2
        }
        val decoded = BitmapFactory.decodeByteArray(
            bytes,
            0,
            bytes.size,
            BitmapFactory.Options().apply { inSampleSize = sample }
        ) ?: return null
        val scale = min(
            maxWidth.toFloat() / decoded.width,
            maxHeight.toFloat() / decoded.height
        ).coerceAtMost(1f)
        val width = max(1, (decoded.width * scale).roundToInt())
        val height = max(1, (decoded.height * scale).roundToInt())
        val scaled = Bitmap.createScaledBitmap(decoded, width, height, true)
        if (scaled !== decoded) decoded.recycle()
        return scaled
    }
}
