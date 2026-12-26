package com.sneg.hiemal.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import com.sneg.hiemal.MainActivity
import com.sneg.hiemal.R
import org.json.JSONObject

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
        updateFavourites(context)
    }

    fun updateFavourites(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            ComponentName(context, HiemalFavouriteWidgetProvider::class.java)
        )
        if (ids.isNotEmpty()) updateFavourite(context, manager, ids)
    }

    fun updateFavourite(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val design = HiemalWidgetStore.favourite(context)
        val show = design?.optInt("id", 0)?.takeIf { it > 0 }
        ids.forEach { widgetId ->
            val (width, height) = sizeOf(manager, widgetId, 250, 110)
            val art = HiemalWidgetArt(context, width, height)
            art.favourite(design)
            manager.updateAppWidget(
                widgetId,
                views(context, art, design?.optString("title").orEmpty(), listOfNotNull(show))
            )
        }
    }

    /** Asks the launcher to place it; false when this launcher cannot. */
    fun pinFavourite(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context)
        if (!manager.isRequestPinAppWidgetSupported) return false
        val art = HiemalWidgetArt(context, 320, 150)
        art.favourite(HiemalWidgetStore.favourite(context))
        val preview = Bundle().apply {
            putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, views(context, art, "", emptyList()))
        }
        return manager.requestPinAppWidget(
            ComponentName(context, HiemalFavouriteWidgetProvider::class.java), preview, null
        )
    }

    fun updateWatching(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        val snapshot = read(context)
        val items = snapshot?.items ?: emptyList()
        ids.forEach { widgetId ->
            val (width, height) = sizeOf(manager, widgetId, 250, 110)
            val art = HiemalWidgetArt(context, width, height)
            val shown = art.watching(items, snapshot?.user != null)
            val spoken = items.take(shown).joinToString { "${it.title}, episode ${it.watched}" }
            manager.updateAppWidget(
                widgetId,
                views(context, art, spoken, items.take(shown).map { it.id })
            )
        }
    }

    fun updateAiring(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
    ) {
        val snapshot = read(context)
        val release = snapshot?.upcoming?.firstOrNull()
        ids.forEach { widgetId ->
            val (width, height) = sizeOf(manager, widgetId, 180, 110)
            val art = HiemalWidgetArt(context, width, height)
            art.nextUp(release, snapshot?.user != null)
            manager.updateAppWidget(
                widgetId,
                views(context, art, release?.title ?: "", listOfNotNull(release).map { it.id })
            )
        }
    }

    /** Portrait size in dp; launchers that report nothing get the default. */
    private fun sizeOf(
        manager: AppWidgetManager,
        id: Int,
        width: Int,
        height: Int,
    ): Pair<Int, Int> {
        val options = manager.getAppWidgetOptions(id)
        val w = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val h = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return (if (w > 0) w else width).coerceAtMost(720) to
            (if (h > 0) h else height).coerceAtMost(480)
    }

    /** The drawing, with one tap area per title laid over it. */
    private fun views(
        context: Context,
        art: HiemalWidgetArt,
        description: String,
        ids: List<Int?>,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_canvas)
        views.setImageViewBitmap(R.id.widget_art, art.bitmap)
        views.setContentDescription(R.id.widget_art, "Hiemal. $description")
        views.setOnClickPendingIntent(R.id.widget_root, openApp(context, null))
        SLOTS.forEachIndexed { index, slot ->
            views.setViewVisibility(slot, if (index < ids.size) View.VISIBLE else View.GONE)
            if (index < ids.size) views.setOnClickPendingIntent(slot, openApp(context, ids[index]))
        }
        return views
    }

    private val SLOTS = intArrayOf(
        R.id.widget_slot_1, R.id.widget_slot_2, R.id.widget_slot_3,
        R.id.widget_slot_4, R.id.widget_slot_5, R.id.widget_slot_6,
    )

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

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        HiemalWidgetUpdater.updateWatching(context, appWidgetManager, intArrayOf(appWidgetId))
    }
}

class HiemalFavouriteWidgetProvider : android.appwidget.AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        HiemalWidgetUpdater.updateFavourite(context, appWidgetManager, appWidgetIds)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        HiemalWidgetUpdater.updateFavourite(context, appWidgetManager, intArrayOf(appWidgetId))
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

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        HiemalWidgetUpdater.updateAiring(context, appWidgetManager, intArrayOf(appWidgetId))
    }
}
