package com.sneg.hiemal

import android.Manifest
import android.app.ActivityManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import androidx.annotation.RequiresApi
import com.sneg.hiemal.widget.HiemalWidgetArt
import com.sneg.hiemal.widget.HiemalWidgetUpdater
import com.sneg.hiemal.widget.HiemalWidgetStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/** Small Android-only bridge for image export and home-screen widget sync. */
class HiemalNativeBridge(
    context: Context,
    messenger: BinaryMessenger,
) {
    private val appContext = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val channel = MethodChannel(messenger, CHANNEL)
    private val updates = MethodChannel(messenger, UPDATE_CHANNEL)
    private var music: YearMusic? = null
    private val sounds by lazy { ShortSounds(appContext) }

    init {
        HiemalUpdater.onStatus = { status ->
            main.post { updates.invokeMethod("installStatus", status) }
        }
        updates.setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            when (call.method) {
                "canInstall" -> result.success(HiemalUpdater.canInstall(appContext))
                "openInstallSettings" -> {
                    HiemalUpdater.openInstallSettings(appContext)
                    result.success(null)
                }
                "problemWith", "install" -> io.execute {
                    try {
                        // Only the app's own cache is ever installed from.
                        val file = File(path ?: "").canonicalFile
                        require(file.startsWith(appContext.cacheDir.canonicalFile))
                        val answer = if (call.method == "install") {
                            HiemalUpdater.install(appContext, file)
                            null
                        } else {
                            HiemalUpdater.problemWith(appContext, file, call.argument("sha256"))
                        }
                        main.post { result.success(answer) }
                    } catch (e: Exception) {
                        main.post { result.error("install_failed", e.message, null) }
                    }
                }
                else -> result.notImplemented()
            }
        }
        channel.setMethodCallHandler { call, result ->
      when (call.method) {
        "isLowRamDevice" -> {
          val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
          result.success(am?.isLowRamDevice == true)
        }
        // Since Android 12 only the user can let an app open web links.
        "openLinkSettings" -> {
          val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS
          } else {
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS
          }
          val intent = Intent(action, Uri.parse("package:${appContext.packageName}"))
              .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
          try {
            appContext.startActivity(intent)
            result.success(true)
          } catch (e: ActivityNotFoundException) {
            result.success(false)
          }
        }
        "encodeJpeg" -> {
                    try {
                        val bytes = call.argument<ByteArray>("bytes")
                        val quality = (call.argument<Int>("quality") ?: 92).coerceIn(1, 100)
                        if (bytes == null) {
                            result.error("bad_args", "missing bytes", null)
                        } else {
                            result.success(encodeJpeg(bytes, quality))
                        }
                    } catch (e: Exception) {
                        result.error("encode_failed", e.message, null)
                    }
                }
                "saveToGallery" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName")
                    val mime = call.argument<String>("mimeType") ?: "image/png"
                    if (bytes == null || fileName.isNullOrBlank()) {
                        result.error("bad_args", "missing bytes or file name", null)
                        return@setMethodCallHandler
                    }
                    io.execute {
                        try {
                            val saved = saveToGallery(bytes, fileName, mime)
                            main.post { result.success(saved) }
                        } catch (e: PermissionRequired) {
                            main.post { result.error("permission_required", e.message, null) }
                        } catch (e: Exception) {
                            main.post { result.error("save_failed", e.message, null) }
                        }
                    }
                }
                // From the gallery, not from the app's own files: Instagram opens
                // the picture later, when a borrowed private file is gone.
                "shareImage" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName")
                    if (bytes == null || fileName.isNullOrBlank() ||
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q
                    ) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    io.execute {
                        try {
                            val mime = if (fileName.endsWith(".png")) "image/png" else "image/jpeg"
                            val uri = insertImage(bytes, fileName, mime)
                            main.post {
                                if (uri != null) shareImage(uri, mime)
                                result.success(uri != null)
                            }
                        } catch (e: Exception) {
                            main.post { result.error("share_failed", e.message, null) }
                        }
                    }
                }
                "updateWidgetData" -> {
                    val snapshot = call.argument<String>("snapshot")
                    val posters = call.argument<Map<String, Any?>>("posters")
                    if (snapshot == null) {
                        result.error("bad_args", "missing snapshot", null)
                        return@setMethodCallHandler
                    }
                    io.execute {
                        try {
                            HiemalWidgetStore.save(appContext, snapshot, posters)
                            main.post {
                                try {
                                    HiemalWidgetUpdater.updateAll(appContext)
                                    result.success(true)
                                } catch (e: Exception) {
                                    result.error("widget_failed", e.message, null)
                                }
                            }
                        } catch (e: Exception) {
                            main.post { result.error("widget_failed", e.message, null) }
                        }
                    }
                }
                "loadMusic" -> {
                    music?.release()
                    music = null
                    val asset = call.argument<String>("asset")!!
                    val chorus = call.argument<Double>("chorus")!!
                    val beat = call.argument<Double>("beat")!!
                    io.execute {
                        try {
                            val next = YearMusic(appContext, asset, chorus, beat)
                            main.post {
                                music?.release()
                                music = next
                                result.success(null)
                            }
                        } catch (e: Exception) {
                            main.post { result.error("music_failed", e.message, null) }
                        }
                    }
                }
                "playMusic" -> result.success(music?.play(call.argument<Boolean>("force") == true) == true)
                "stopMusic" -> {
                    music?.stop()
                    result.success(null)
                }
                "wholeSong" -> {
                    music?.whole(call.argument<Boolean>("on") == true)
                    result.success(null)
                }
                "songFrom" -> {
                    val at = call.argument<Double>("at")!!
                    music?.from(at) { result.success(true) } ?: result.success(false)
                }
                "loadSounds" -> {
                    call.argument<List<String>>("assets")!!.forEach(sounds::load)
                    result.success(null)
                }
                "playSound" -> {
                    sounds.play(call.argument<String>("asset")!!, call.argument<Double>("volume")!!.toFloat())
                    result.success(null)
                }
                "songAt" -> result.success(music?.at() ?: -1.0)
                "releaseMusic" -> {
                    music?.release()
                    music = null
                    result.success(null)
                }
                "getFavouriteWidget" ->
                    result.success(HiemalWidgetStore.favourite(appContext)?.toString())
                "setFavouriteWidget" -> io.execute {
                    try {
                        HiemalWidgetStore.saveFavourite(
                            appContext,
                            call.argument<String>("design") ?: "{}",
                            call.argument<ByteArray>("poster"),
                            call.argument<ByteArray>("photo"),
                        )
                        main.post {
                            HiemalWidgetUpdater.updateFavourites(appContext)
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        main.post { result.error("widget_failed", e.message, null) }
                    }
                }
                // The widget's own drawing, so what is shown is what comes out.
                "drawFavouriteWidget" -> io.execute {
                    try {
                        val art = HiemalWidgetArt(
                            appContext,
                            call.argument<Int>("width") ?: 320,
                            call.argument<Int>("height") ?: 150,
                        )
                        val out = ByteArrayOutputStream()
                        art.favourite(HiemalWidgetStore.favourite(appContext))
                            .compress(Bitmap.CompressFormat.PNG, 100, out)
                        main.post { result.success(out.toByteArray()) }
                    } catch (e: Exception) {
                        main.post { result.error("widget_failed", e.message, null) }
                    }
                }
                "pinFavouriteWidget" ->
                    result.success(HiemalWidgetUpdater.pinFavourite(appContext))
                "getWidgetData" -> result.success(HiemalWidgetStore.readSnapshot(appContext))
                "hasWidgetPoster" -> {
                    val id = call.argument<String>("id")
                    result.success(id != null && HiemalWidgetStore.hasPoster(appContext, id))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun encodeJpeg(png: ByteArray, quality: Int): ByteArray {
        val bitmap = BitmapFactory.decodeByteArray(png, 0, png.size)
            ?: throw IllegalArgumentException("could not decode image")
        try {
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            return out.toByteArray()
        } finally {
            bitmap.recycle()
        }
    }

    private fun shareImage(uri: Uri, mime: String) {
        val send = Intent(Intent.ACTION_SEND)
            .setType(mime)
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri(null, uri)
        appContext.startActivity(
            Intent.createChooser(send, null)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        )
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun insertImage(bytes: ByteArray, fileName: String, mime: String): Uri? {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, mime)
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                Environment.DIRECTORY_PICTURES + "/Hiemal"
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val resolver = appContext.contentResolver
        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: return null
        try {
            resolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("could not open output stream")
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return uri
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    private fun saveToGallery(bytes: ByteArray, fileName: String, mime: String): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return insertImage(bytes, fileName, mime) != null
        }

        // Android 9 and below write to the public Pictures folder.
        if (appContext.checkSelfPermission(
                Manifest.permission.WRITE_EXTERNAL_STORAGE
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            throw PermissionRequired()
        }
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
            "Hiemal"
        ).apply { mkdirs() }
        val file = File(dir, fileName)
        file.writeBytes(bytes)
        MediaScannerConnection.scanFile(
            appContext,
            arrayOf(file.absolutePath),
            arrayOf(mime),
            null
        )
        return true
    }

    /** Signals the Dart side to request the legacy storage permission. */
    private class PermissionRequired : Exception("permission_required") {
        override val message: String get() = "permission_required"
    }

    companion object {
        const val CHANNEL = "com.sneg.hiemal/native"
        const val UPDATE_CHANNEL = "com.sneg.hiemal/update"
    }
}
