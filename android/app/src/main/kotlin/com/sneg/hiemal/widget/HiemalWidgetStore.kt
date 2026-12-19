package com.sneg.hiemal.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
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
    private const val POSTER_DIR = "widget_posters_v3"
    private val LEGACY_POSTER_DIRS = listOf("widget_posters", "widget_posters_v2")
    private const val POSTER_WIDTH = 260
    private const val POSTER_HEIGHT = 390

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun readSnapshot(context: Context): String? =
        prefs(context).getString(KEY_SNAPSHOT, null)

    fun posterFile(context: Context, id: String): File =
        File(File(context.filesDir, POSTER_DIR), "$id.png")

    fun hasPoster(context: Context, id: String): Boolean =
        posterFile(context, id).isFile

    fun decodePoster(context: Context, id: String?): Bitmap? {
        if (id.isNullOrBlank()) return null
        val file = posterFile(context, id)
        if (!file.isFile) return null
        return try {
            BitmapFactory.decodeFile(file.absolutePath)
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Stores the JSON snapshot and writes any new poster bytes. Files for
     * titles no longer in the snapshot are pruned so storage stays tiny.
     */
    fun save(context: Context, snapshot: String, posters: Map<String, Any?>?) {
        // v2: larger corner radius. Drop the old cache so every poster is
        // redrawn with the new shape on the next sync.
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
                val cornerRadius = min(scaled.width, scaled.height) * 0.18f
                val rounded = roundCorners(scaled, cornerRadius)
                FileOutputStream(File(dir, "$id.png")).use { out ->
                    rounded.compress(Bitmap.CompressFormat.PNG, 100, out)
                }
                rounded.recycle()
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

    private fun decodeScaled(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= POSTER_WIDTH &&
            bounds.outHeight / (sample * 2) >= POSTER_HEIGHT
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
            POSTER_WIDTH.toFloat() / decoded.width,
            POSTER_HEIGHT.toFloat() / decoded.height
        ).coerceAtMost(1f)
        val width = max(1, (decoded.width * scale).roundToInt())
        val height = max(1, (decoded.height * scale).roundToInt())
        val scaled = Bitmap.createScaledBitmap(decoded, width, height, true)
        if (scaled !== decoded) decoded.recycle()
        return scaled
    }

    private fun roundCorners(source: Bitmap, radius: Float): Bitmap {
        val out = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val rect = RectF(0f, 0f, source.width.toFloat(), source.height.toFloat())
        val path = Path().apply {
            addRoundRect(rect, radius, radius, Path.Direction.CW)
        }
        paint.color = Color.BLACK
        canvas.drawPath(path, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(source, 0f, 0f, paint)
        paint.xfermode = null
        if (source !== out) source.recycle()
        return out
    }
}
