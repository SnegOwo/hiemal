package com.sneg.hiemal

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.io.File
import java.security.MessageDigest

/** Checks a downloaded APK and hands it to Android's own installer. */
object HiemalUpdater {
    /** Receives "done", "cancelled" or "failed" while the app is alive. */
    var onStatus: ((String) -> Unit)? = null

    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            context.packageManager.canRequestPackageInstalls()

    fun openInstallSettings(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        context.startActivity(
            Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        )
    }

    /**
     * Null when [file] may replace this app, otherwise why not. Android checks
     * the signature again itself; doing it here gives a readable reason before
     * the user is asked to confirm anything.
     */
    fun problemWith(context: Context, file: File, sha256: String?): String? {
        if (!file.isFile) return "missing"
        if (sha256 != null && !digest(file).equals(sha256, ignoreCase = true)) return "damaged"
        val pm = context.packageManager
        val update = pm.getPackageArchiveInfo(file.absolutePath, SIGNATURE_FLAG) ?: return "damaged"
        if (update.packageName != context.packageName) return "other_app"
        val installed = pm.getPackageInfo(context.packageName, SIGNATURE_FLAG)
        val signer = signers(installed)
        if (signer.isEmpty() || signers(update) != signer) return "other_signer"
        if (versionCode(update) <= versionCode(installed)) return "not_newer"
        return null
    }

    fun install(context: Context, file: File) {
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL
        ).apply {
            setAppPackageName(context.packageName)
            setSize(file.length())
            // Once Hiemal has installed itself, Android 12+ can skip the prompt.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
        }
        val id = installer.createSession(params)
        try {
            installer.openSession(id).use { session ->
                session.openWrite("hiemal.apk", 0, file.length()).use { out ->
                    file.inputStream().use { it.copyTo(out) }
                    session.fsync(out)
                }
                val intent = Intent(context, HiemalInstallReceiver::class.java)
                // The installer fills in the result, so this one is mutable.
                val mutable =
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
                session.commit(
                    PendingIntent.getBroadcast(
                        context, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or mutable
                    ).intentSender
                )
            }
        } catch (e: Exception) {
            installer.abandonSession(id)
            throw e
        }
    }

    private fun digest(file: File): String {
        val sha = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(1 shl 16)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                sha.update(buffer, 0, read)
            }
        }
        return sha.digest().joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private val SIGNATURE_FLAG =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners
        } else {
            info.signatures
        }
        return signatures.orEmpty().map { it.toCharsString() }.toSet()
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            info.versionCode.toLong()
        }
}

/** Installer results. Not exported: only the system reaches it. */
class HiemalInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                if (confirm == null) {
                    HiemalUpdater.onStatus?.invoke("failed")
                } else {
                    context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            }
            PackageInstaller.STATUS_SUCCESS -> HiemalUpdater.onStatus?.invoke("done")
            PackageInstaller.STATUS_FAILURE_ABORTED -> HiemalUpdater.onStatus?.invoke("cancelled")
            else -> HiemalUpdater.onStatus?.invoke("failed")
        }
    }
}