package com.sneg.hiemal.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import com.sneg.hiemal.MainActivity
import com.sneg.hiemal.R
import org.json.JSONObject
import java.util.Locale
import kotlin.math.max

data class HiemalWidgetItem(
    val id: Int?,
    val title: String,
    val watched: Int,
    val total: Int?,
    val posterId: String?,
)

data class HiemalWidgetUpcoming(
    val id: Int?,
    val title: String,
    val episode: Int?,
    val airTime: Long?,
    val posterId: String?,
)

data class HiemalWidgetSnapshot(
    val user: String?,
    val items: List<HiemalWidgetItem>,
    val upcoming: List<HiemalWidgetUpcoming>,
)

/** Renders the home-screen widgets from the snapshot pushed by Flutter. */
object HiemalWidgetUpdater {
    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val watching = manager.getAppWidgetIds(
            ComponentName(context, HiemalWatchingWidgetProvider::class.java)
        )
        if (watching.isNotEmpty()) updateWatching(context, manager, watching)
        val airing = manager.getAppWidgetIds(
            ComponentName(context, HiemalAiringWidgetProvider::class.java)
        )
        if (airing.isNotEmpty()) updateAiring(context, manager, airing)
    }

    fun updateWatching(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        val snapshot = read(context)
        ids.forEach { widgetId ->
            val items = snapshot?.items ?: emptyList()
            val single = items.size == 1
            val views = RemoteViews(
                context.packageName,
                if (single) R.layout.widget_watching_one else R.layout.widget_watching
            )
            views.setOnClickPendingIntent(R.id.widget_watching_root, openApp(context, null))
            val bitmaps = mutableListOf<Bitmap>()
            val user = snapshot?.user?.takeIf { it.isNotBlank() }?.let { "@$it" } ?: "HIEMAL"
            views.setTextViewText(R.id.widget_watching_user, user)

            if (items.isEmpty()) {
                views.setViewVisibility(R.id.widget_watching_content, View.VISIBLE)
                views.setViewVisibility(R.id.widget_watching_rows, View.GONE)
                views.setViewVisibility(R.id.widget_watching_empty, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_watching_empty,
                    if (snapshot == null) {
                        "Open Hiemal to sync your watchlist"
                    } else {
                        "Nothing in your watching list"
                    }
                )
            } else {
                views.setViewVisibility(R.id.widget_watching_content, View.VISIBLE)
                views.setViewVisibility(R.id.widget_watching_rows, View.VISIBLE)
                views.setViewVisibility(R.id.widget_watching_empty, View.GONE)
                val rowCount = if (single) 1 else 2
                for (i in 0 until rowCount) {
                    val rowId = viewId("widget_watching_row", i)
                    if (i >= items.size) {
                        views.setViewVisibility(rowId, View.GONE)
                        continue
                    }
                    val item = items[i]
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(viewId("widget_watching_title", i), item.title)
                    views.setTextViewText(
                        viewId("widget_watching_meta", i),
                        episodeLine(item.watched, item.total)
                    )
                    val progressId = viewId("widget_watching_progress", i)
                    val total = item.total
                    if (total != null && total > 0) {
                        views.setViewVisibility(progressId, View.VISIBLE)
                        views.setProgressBar(
                            progressId,
                            total,
                            item.watched.coerceIn(0, total),
                            false
                        )
                    } else {
                        views.setViewVisibility(progressId, View.GONE)
                    }
                    val posterId = viewId("widget_watching_poster", i)
                    val bitmap = HiemalWidgetStore.decodePoster(context, item.posterId)
                    if (bitmap != null) {
                        bitmaps.add(bitmap)
                        views.setImageViewBitmap(posterId, bitmap)
                    } else {
                        views.setImageViewResource(posterId, R.drawable.widget_poster_placeholder)
                    }
                    views.setOnClickPendingIntent(
                        rowId,
                        openApp(context, item.id)
                    )
                }
            }
            manager.updateAppWidget(widgetId, views)
            bitmaps.forEach { it.recycle() }
        }
    }

    fun updateAiring(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        val snapshot = read(context)
        ids.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_airing)
            views.setOnClickPendingIntent(R.id.widget_airing_root, openApp(context, null))
            val bitmaps = mutableListOf<Bitmap>()
            views.setTextViewText(
                R.id.widget_airing_user,
                snapshot?.user?.takeIf { it.isNotBlank() }?.let { "@$it" } ?: "HIEMAL"
            )
            val upcoming = snapshot?.upcoming ?: emptyList()
            if (upcoming.isEmpty()) {
                views.setViewVisibility(R.id.widget_airing_content, View.VISIBLE)
                views.setViewVisibility(R.id.widget_airing_rows, View.GONE)
                views.setViewVisibility(R.id.widget_airing_empty, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_airing_empty,
                    if (snapshot == null) {
                        "Open Hiemal to see what's next"
                    } else {
                        "No episodes in the next 7 days"
                    }
                )
            } else {
                views.setViewVisibility(R.id.widget_airing_content, View.VISIBLE)
                views.setViewVisibility(R.id.widget_airing_rows, View.VISIBLE)
                views.setViewVisibility(R.id.widget_airing_empty, View.GONE)
                for (i in 0 until 1) {
                    val rowId = viewId("widget_airing_row", i)
                    if (i >= upcoming.size) {
                        views.setViewVisibility(rowId, View.GONE)
                        continue
                    }
                    val release = upcoming[i]
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(viewId("widget_airing_title", i), release.title)
                    views.setTextViewText(
                        viewId("widget_airing_meta", i),
                        releaseLine(release.episode, release.airTime)
                    )
                    val posterId = viewId("widget_airing_poster", i)
                    val bitmap = HiemalWidgetStore.decodePoster(context, release.posterId)
                    if (bitmap != null) {
                        bitmaps.add(bitmap)
                        views.setImageViewBitmap(posterId, bitmap)
                    } else {
                        views.setImageViewResource(posterId, R.drawable.widget_poster_placeholder)
                    }
                    views.setOnClickPendingIntent(rowId, openApp(context, release.id))
                }
            }
            manager.updateAppWidget(widgetId, views)
            bitmaps.forEach { it.recycle() }
        }
    }

    private fun episodeLine(watched: Int, total: Int?): String {
        return if (total != null && total > 0) {
            "EP $watched / $total"
        } else {
            "EP $watched"
        }
    }

    private fun releaseLine(episode: Int?, airTime: Long?): String {
        val parts = mutableListOf<String>()
        if (episode != null && episode > 0) parts.add("EP $episode")
        if (airTime != null) parts.add(whenText(airTime))
        return parts.joinToString("  ·  ")
    }

    private fun whenText(airTime: Long): String {
        val diff = airTime - System.currentTimeMillis()
        if (diff <= 0) return "airing now"
        val minutes = max(1L, diff / 60000L)
        val days = minutes / (60 * 24)
        val hours = (minutes % (60 * 24)) / 60
        val mins = minutes % 60
        return when {
            days > 0 -> String.format(Locale.US, "in %dd %dh", days, hours)
            hours > 0 -> String.format(Locale.US, "in %dh %dm", hours, mins)
            else -> String.format(Locale.US, "in %dm", mins)
        }
    }

    private fun read(context: Context): HiemalWidgetSnapshot? {
        val raw = HiemalWidgetStore.readSnapshot(context) ?: return null
        return try {
            val root = JSONObject(raw)
            val items = mutableListOf<HiemalWidgetItem>()
            val itemArray = root.optJSONArray("items")
            if (itemArray != null) {
                for (i in 0 until itemArray.length()) {
                    val obj = itemArray.optJSONObject(i) ?: continue
                    items.add(
                        HiemalWidgetItem(
                            id = optInt(obj, "id"),
                            title = obj.optString("title", "Untitled"),
                            watched = obj.optInt("episodesWatched", 0),
                            total = optInt(obj, "totalEpisodes"),
                            posterId = obj.optString("posterId", "").takeIf { it.isNotBlank() },
                        )
                    )
                }
            }
            val upcoming = mutableListOf<HiemalWidgetUpcoming>()
            val upcomingArray = root.optJSONArray("upcoming")
            if (upcomingArray != null) {
                for (i in 0 until upcomingArray.length()) {
                    val obj = upcomingArray.optJSONObject(i) ?: continue
                    upcoming.add(
                        HiemalWidgetUpcoming(
                            id = optInt(obj, "id"),
                            title = obj.optString("title", "Untitled"),
                            episode = optInt(obj, "episode"),
                            airTime = optLong(obj, "airTime"),
                            posterId = obj.optString("posterId", "").takeIf { it.isNotBlank() },
                        )
                    )
                }
            }
            HiemalWidgetSnapshot(
                user = if (root.isNull("user")) {
                    null
                } else {
                    root.optString("user", "").takeIf { it.isNotBlank() }
                },
                items = items,
                upcoming = upcoming,
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun optInt(obj: JSONObject, key: String): Int? =
        if (!obj.has(key) || obj.isNull(key)) null else obj.optInt(key)

    private fun optLong(obj: JSONObject, key: String): Long? =
        if (!obj.has(key) || obj.isNull(key)) null else obj.optLong(key)

    private fun viewId(prefix: String, index: Int): Int = when (prefix) {
        "widget_watching_row" ->
            if (index == 0) R.id.widget_watching_row_1 else R.id.widget_watching_row_2
        "widget_watching_poster" ->
            if (index == 0) R.id.widget_watching_poster_1 else R.id.widget_watching_poster_2
        "widget_watching_title" ->
            if (index == 0) R.id.widget_watching_title_1 else R.id.widget_watching_title_2
        "widget_watching_meta" ->
            if (index == 0) R.id.widget_watching_meta_1 else R.id.widget_watching_meta_2
        "widget_watching_progress" ->
            if (index == 0) R.id.widget_watching_progress_1 else R.id.widget_watching_progress_2
        "widget_airing_row" -> R.id.widget_airing_row_1
        "widget_airing_poster" -> R.id.widget_airing_poster_1
        "widget_airing_title" -> R.id.widget_airing_title_1
        "widget_airing_meta" -> R.id.widget_airing_meta_1
        else -> R.id.widget_watching_root
    }

    private fun openApp(context: Context, animeId: Int?): PendingIntent {
        val intent = if (animeId != null) {
            Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://myanimelist.net/anime/$animeId/_")
            ).setPackage(context.packageName)
        } else {
            Intent(context, MainActivity::class.java)
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            animeId ?: 0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}

class HiemalWatchingWidgetProvider : android.appwidget.AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        HiemalWidgetUpdater.updateWatching(context, appWidgetManager, appWidgetIds)
    }
}

class HiemalAiringWidgetProvider : android.appwidget.AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        HiemalWidgetUpdater.updateAiring(context, appWidgetManager, appWidgetIds)
    }
}
