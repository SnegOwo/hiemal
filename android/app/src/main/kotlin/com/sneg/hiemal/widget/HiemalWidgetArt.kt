package com.sneg.hiemal.widget

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.text.format.DateFormat
import android.text.format.DateUtils
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import org.json.JSONObject
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Draws the home-screen widgets, so they get Hiemal's own fonts and fit the
 * exact size the user gave them. All measures are in dp.
 */
class HiemalWidgetArt(private val context: Context, width: Int, height: Int) {
    private val w = width.toFloat()
    private val h = height.toFloat()
    private val density = context.resources.displayMetrics.density.coerceAtMost(3f)
    private val type = context.resources.configuration.fontScale.coerceIn(0.9f, 1.2f)
    val bitmap: Bitmap = Bitmap.createBitmap(
        max(1, (w * density).toInt()), max(1, (h * density).toInt()), Bitmap.Config.ARGB_8888
    )
    private val canvas = Canvas(bitmap).also { it.scale(density, density) }

    private val dark = context.resources.configuration.uiMode and
        Configuration.UI_MODE_NIGHT_MASK != Configuration.UI_MODE_NIGHT_NO
    private val ground = if (dark) 0xFF0C0C0C.toInt() else 0xFFFFFFFF.toInt()
    private val panel = if (dark) 0xFF1C1C1C.toInt() else 0xFFECECEC.toInt()
    private val line = if (dark) 0xFF2A2A2A.toInt() else 0xFFE0E0E0.toInt()
    private val ink = if (dark) 0xFFF5F5F5.toInt() else 0xFF161616.toInt()
    private val soft = if (dark) 0xFFA3A3A3.toInt() else 0xFF666666.toInt()

    /** The next episode: when it airs is the big thing, on its own poster. */
    fun nextUp(release: HiemalWidgetUpcoming?, synced: Boolean): Bitmap {
        surface()
        if (release == null) {
            quiet(if (synced) "nothing airs this week" else "open hiemal to see what's next")
            return bitmap
        }
        val poster = HiemalWidgetStore.decodePoster(context, release.posterId)
        val episode = release.episode?.takeIf { it > 0 }?.let { "episode $it" }
        if (h < 96f) {
            val side = h - 16f
            poster(poster, RectF(8f, 8f, 8f + side * .75f, 8f + side), 12f)
            val x = 8f + side * .75f + 12f
            val room = w - x - 14f
            val title = text(release.title, geist(15f, 650), ink, room, 1)
            val about = text(
                listOfNotNull("${day(release.airTime)} ${clock(release.airTime)}".trim(), episode)
                    .joinToString("  \u00b7  "),
                geist(13f, 500), soft, room, 1
            )
            var y = (h - title.height - 3f - about.height) / 2f
            title.at(x, y); y += title.height + 3f
            about.at(x, y)
            return bitmap
        }

        val art = min(h * .84f, w * .52f)
        canvas.save()
        canvas.clipPath(rounded(RectF(0f, 0f, w, h), CORNER))
        poster(poster, RectF(w - art, 0f, w, h), 0f)
        // The poster melts into the surface, so the words keep a plain ground.
        val fade = Paint()
        fade.shader = LinearGradient(
            w - art - 1f, 0f, w - art * .12f, 0f, ground, ground and 0x00FFFFFF, Shader.TileMode.CLAMP
        )
        canvas.drawRect(w - art - 1f, 0f, w, h, fade)
        canvas.restore()

        val x = 18f
        val room = w - art * .72f - x
        val day = text(day(release.airTime), geist(14f, 600), soft, room, 1)
        val time = fitted(clock(release.airTime), min(46f, h * .32f), room)
        val title = text(release.title, geist(15f, 650), ink, room, if (h < 112f) 1 else 2)
        val about = if (episode != null && h >= 140f) text(episode, geist(13f, 500), soft, room, 1) else null
        val total = day.height + time.height + 6f + title.height + (about?.let { it.height + 2f } ?: 0f)
        var y = max(10f, (h - total) / 2f)
        day.at(x, y); y += day.height
        time.at(x - 1f, y); y += time.height + 6f
        title.at(x, y); y += title.height + 2f
        about?.at(x, y)
        outline()
        return bitmap
    }

    /** Posters in a row, as many as fit. Returns how many were drawn. */
    fun watching(items: List<HiemalWidgetItem>, synced: Boolean): Int {
        surface()
        if (items.isEmpty()) {
            quiet(if (synced) "you're all caught up" else "open hiemal to fill this")
            return 0
        }
        val pad = 10f
        val gap = 8f
        val tall = h - 2 * pad
        val natural = tall * 2f / 3f
        val fits = ((w - 2 * pad + gap) / (max(natural * .7f, 60f) + gap)).toInt()
        val count = min(items.size, fits.coerceIn(1, MAX_ITEMS))
        val cell = (w - 2 * pad - gap * (count - 1)) / count
        for (i in 0 until count) {
            val left = pad + i * (cell + gap)
            val box = RectF(left, pad, left + cell, pad + tall)
            if (cell > natural * 1.7f) wide(items[i], box, natural) else tall(items[i], box)
        }
        outline()
        return count
    }

    /** One show, the way its owner designed it in the app. */
    fun favourite(design: JSONObject?): Bitmap {
        surface()
        val name = design?.optString("title").orEmpty()
        if (name.isBlank()) {
            quiet("choose your favourite in hiemal")
            return bitmap
        }
        val about = design?.optString("about").orEmpty()
        val words = design?.optBoolean("words", true) != false
        val ground = design?.optString("background") ?: "poster"
        val poster = HiemalWidgetStore.favouriteImage(context, "poster")
        val photo = if (ground == "photo") HiemalWidgetStore.favouriteImage(context, "photo") else null
        val full = RectF(0f, 0f, w, h)

        canvas.save()
        canvas.clipPath(rounded(full, CORNER))
        if (ground == "poster" || (ground == "photo" && photo == null)) {
            poster(poster, full, 0f)
            if (words) shade(full, min(110f, h * .7f))
            canvas.restore()
            if (words) under(name, about, h - 14f, Color.WHITE, 0xCCFFFFFF.toInt(), if (h < 150f) 1 else 2)
            outline()
            return bitmap
        }
        if (photo != null) {
            poster(photo, full, 0f)
            canvas.drawRect(full, Paint().apply { color = 0x4D000000 })
        } else {
            snow()
        }
        canvas.restore()

        val strong = if (photo != null) Color.WHITE else ink
        val quiet = if (photo != null) 0xCCFFFFFF.toInt() else soft
        val pad = 14f
        if (words && w > h * 1.15f) {
            val tall = h - 2 * pad
            val card = RectF(pad, pad, pad + tall * 2f / 3f, pad + tall)
            poster(poster, card, INNER)
            val x = card.right + 16f
            val room = w - x - 16f
            val title = text(name, geist(min(22f, h * .15f), 700), strong, room, if (h < 100f) 1 else 3)
            val line = if (about.isBlank()) null else text(about, geist(14f, 550), quiet, room, 1)
            var y = (h - title.height - (line?.let { it.height + 5f } ?: 0f)) / 2f
            title.at(x, y); y += title.height + 5f
            line?.at(x, y)
        } else {
            val below = if (words) (if (h < 110f) 26f else 44f) * type else 0f
            val tall = min(h - 2 * pad - below, (w - 2 * pad) * 1.5f)
            val wide = tall * 2f / 3f
            val top = (h - below - tall) / 2f
            poster(poster, RectF((w - wide) / 2f, top, (w + wide) / 2f, top + tall), INNER)
            if (words) under(name, about, h - 12f, strong, quiet, 1)
        }
        outline()
        return bitmap
    }

    /** The name and one line, standing on [bottom]. */
    private fun under(
        name: String, about: String, bottom: Float, strong: Int, quiet: Int, lines: Int,
    ) {
        val room = w - 32f
        val line = if (about.isBlank() || h < 110f) null else text(about, geist(13f, 550), quiet, room, 1)
        val title = text(name, geist(17f, 700), strong, room, lines)
        var y = bottom - title.height - (line?.let { it.height + 2f } ?: 0f)
        title.at(16f, y); y += title.height + 2f
        line?.at(16f, y)
    }

    private fun shade(box: RectF, tall: Float) {
        canvas.drawRect(box, Paint().apply {
            shader = LinearGradient(
                0f, box.bottom - tall, 0f, box.bottom,
                Color.TRANSPARENT, 0xE6000000.toInt(), Shader.TileMode.CLAMP
            )
        })
    }

    /** The dithered snowfield of the app. */
    private fun snow() {
        val paint = Paint().apply { color = if (dark) 0xFF4A4A4A.toInt() else 0xFFC4C4C4.toInt() }
        val cell = 5f
        for (row in 0..(h / cell).toInt()) {
            for (column in 0..(w / cell).toInt()) {
                val x = column * cell / w
                val y = row * cell / h
                val cloud = .5f + .5f * sin(x * 5f + 2f * sin(y * 3f + 1f))
                val floor = ((y - .72f - .04f * sin(x * 9f)) / .3f).coerceIn(0f, 1f)
                val light = cloud * .3f * (1f - y * .5f) + floor
                if (light * 64f <= BAYER[(row and 7) * 8 + (column and 7)] + .5f) continue
                canvas.drawRect(column * cell + 1f, row * cell + 1f, column * cell + 4f, row * cell + 4f, paint)
            }
        }
    }

    private fun tall(item: HiemalWidgetItem, box: RectF) {
        poster(HiemalWidgetStore.decodePoster(context, item.posterId), box, INNER)
        val shade = Paint(Paint.ANTI_ALIAS_FLAG)
        shade.shader = LinearGradient(
            0f, box.bottom - min(72f, box.height()), 0f, box.bottom,
            Color.TRANSPARENT, 0xE6000000.toInt(), Shader.TileMode.CLAMP
        )
        canvas.drawPath(rounded(box, INNER), shade)
        val x = box.left + 10f
        val room = box.width() - 20f
        bar(x, box.bottom - 13f, room, item, 0x55FFFFFF, Color.WHITE)
        val count = text(progress(item), geist(13f, 700), Color.WHITE, room, 1)
        count.at(x, box.bottom - 18f - count.height)
    }

    private fun wide(item: HiemalWidgetItem, box: RectF, natural: Float) {
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = panel }
        canvas.drawPath(rounded(box, INNER), fill)
        val art = RectF(box.left, box.top, box.left + min(natural, box.width() * .45f), box.bottom)
        poster(HiemalWidgetStore.decodePoster(context, item.posterId), art, INNER)
        val x = art.right + 12f
        val room = box.right - x - 12f
        val title = text(item.title, geist(16f, 650), ink, room, if (box.height() < 90f) 1 else 3)
        val count = text(progress(item), geist(14f, 500), soft, room, 1)
        var y = box.top + (box.height() - title.height - count.height - 18f) / 2f
        title.at(x, y); y += title.height + 4f
        count.at(x, y); y += count.height + 10f
        bar(x, y, room, item, line, ink)
    }

    private fun progress(item: HiemalWidgetItem): String {
        val total = item.total?.takeIf { it > 0 }
        return if (total != null) "${item.watched} / $total" else "ep ${item.watched}"
    }

    private fun bar(x: Float, y: Float, room: Float, item: HiemalWidgetItem, track: Int, fill: Int) {
        val total = item.total?.takeIf { it > 0 } ?: return
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = track }
        canvas.drawRoundRect(RectF(x, y, x + room, y + 3f), 2f, 2f, paint)
        val done = room * (item.watched.toFloat() / total).coerceIn(0f, 1f)
        if (done <= 0f) return
        paint.color = fill
        canvas.drawRoundRect(RectF(x, y, x + max(3f, done), y + 3f), 2f, 2f, paint)
    }

    /** A snow crystal and one line. */
    private fun quiet(message: String) {
        val label = text(message, geist(14f, 500), soft, w - 28f, 2, Layout.Alignment.ALIGN_CENTER)
        val crystal = if (h < 96f) 0f else min(20f, h * .13f)
        val total = label.height + if (crystal > 0f) crystal * 2 + 12f else 0f
        var y = (h - total) / 2f
        if (crystal > 0f) {
            val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = ink
                strokeWidth = 2f
                strokeCap = Paint.Cap.ROUND
            }
            val cy = y + crystal
            for (arm in 0 until 6) {
                val a = Math.PI / 3 * arm - Math.PI / 2
                fun spot(along: Float, turn: Double = 0.0, from: Pair<Float, Float> = w / 2f to cy) =
                    from.first + (along * cos(a + turn)).toFloat() to
                        from.second + (along * sin(a + turn)).toFloat()
                val tip = spot(crystal)
                canvas.drawLine(w / 2f, cy, tip.first, tip.second, pen)
                val joint = spot(crystal * .58f)
                for (side in listOf(-1, 1)) {
                    val twig = spot(crystal * .34f, side * Math.PI / 3.4, joint)
                    canvas.drawLine(joint.first, joint.second, twig.first, twig.second, pen)
                }
            }
            y += crystal * 2 + 12f
        }
        label.at(14f, y)
        outline()
    }

    private fun surface() {
        canvas.drawPath(
            rounded(RectF(0f, 0f, w, h), CORNER),
            Paint(Paint.ANTI_ALIAS_FLAG).apply { color = ground }
        )
    }

    private fun outline() {
        canvas.drawPath(
            rounded(RectF(.5f, .5f, w - .5f, h - .5f), CORNER),
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = line
                style = Paint.Style.STROKE
                strokeWidth = 1f
            }
        )
    }

    /** Fills [box] with the poster, keeping faces: it crops from the top third. */
    private fun poster(source: Bitmap?, box: RectF, radius: Float) {
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        if (source == null) {
            paint.color = panel
        } else {
            val scale = max(box.width() / source.width, box.height() / source.height)
            val spareX = source.width * scale - box.width()
            val spareY = source.height * scale - box.height()
            paint.shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply {
                    setScale(scale, scale)
                    postTranslate(box.left - spareX / 2f, box.top - spareY / 3f)
                })
            }
        }
        canvas.drawPath(rounded(box, radius), paint)
    }

    private fun rounded(box: RectF, radius: Float) =
        Path().apply { addRoundRect(box, radius, radius, Path.Direction.CW) }

    private fun day(airTime: Long?): String {
        if (airTime == null) return "soon"
        val now = System.currentTimeMillis()
        return when {
            DateUtils.isToday(airTime) -> "today"
            DateUtils.isToday(airTime - DateUtils.DAY_IN_MILLIS) && airTime > now -> "tomorrow"
            else -> SimpleDateFormat("EEEE", Locale.getDefault()).format(Date(airTime)).lowercase()
        }
    }

    /** The hour itself: widgets refresh too rarely for an honest countdown. */
    private fun clock(airTime: Long?): String = when {
        airTime == null -> ""
        airTime <= System.currentTimeMillis() -> "on air"
        else -> DateFormat.getTimeFormat(context).format(Date(airTime))
    }

    private fun geist(size: Float, weight: Int) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = font("Geist-Variable.ttf")
        textSize = size * type
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            fontVariationSettings = "'wght' $weight"
        } else {
            isFakeBoldText = weight >= 600
        }
    }

    private fun font(name: String): Typeface = fonts.getOrPut(name) {
        try {
            Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name")
        } catch (_: RuntimeException) {
            Typeface.DEFAULT_BOLD
        }
    }

    /** One Poppins line, shrunk until it fits. */
    private fun fitted(value: String, size: Float, room: Float): StaticLayout {
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = font("Poppins-Bold.ttf")
            textSize = size
            letterSpacing = -.04f
        }
        val width = paint.measureText(value)
        if (width > room) paint.textSize = size * room / width * .98f
        return text(value, paint, ink, room + 4f, 1)
    }

    private fun text(
        value: String,
        paint: TextPaint,
        color: Int,
        room: Float,
        lines: Int,
        align: Layout.Alignment = Layout.Alignment.ALIGN_NORMAL,
    ): StaticLayout {
        paint.color = color
        return StaticLayout.Builder
            .obtain(value, 0, value.length, paint, max(1, room.toInt()))
            .setAlignment(align)
            .setIncludePad(false)
            .setMaxLines(lines)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build()
    }

    private fun StaticLayout.at(x: Float, y: Float) {
        canvas.save()
        canvas.translate(x, y)
        draw(canvas)
        canvas.restore()
    }

    companion object {
        const val MAX_ITEMS = 6
        private const val CORNER = 26f
        private const val INNER = 17f
        private val fonts = ConcurrentHashMap<String, Typeface>()
        private val BAYER = intArrayOf(
            0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26,
            12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22,
            3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25,
            15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21,
        )
    }
}