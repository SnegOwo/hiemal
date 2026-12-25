package com.sneg.hiemal

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        intent = opened(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(opened(intent))
    }

    /**
     * A link shared from another app is opened like one that was tapped, and
     * a few words are searched for.
     */
    private fun opened(intent: Intent): Intent {
        if (intent.action != Intent.ACTION_SEND) return intent.apply { data = data?.let(::marked) }
        val text = intent.getStringExtra(Intent.EXTRA_TEXT).orEmpty()
        val link = LINK.find(text)?.value?.let(Uri::parse)
            ?: text.trim().takeIf { it.isNotEmpty() && it.length < 80 && "://" !in it }
                ?.let { Uri.parse("https://myanimelist.net/search/" + Uri.encode(it)) }
        if (link == null) {
            Toast.makeText(this, "that's not an anilist or myanimelist link", Toast.LENGTH_LONG).show()
            return Intent(this, MainActivity::class.java).setAction(Intent.ACTION_MAIN)
        }
        return Intent(this, MainActivity::class.java).setAction(Intent.ACTION_VIEW).setData(marked(link))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HiemalNativeBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    /**
     * Flutter only passes the path of a link on when the app is already open.
     * AniList has its own ids, so the path has to say where it came from.
     */
    private fun marked(link: Uri): Uri =
        if (link.host?.endsWith("anilist.co") != true) link
        else link.buildUpon().path("/anilist" + link.path).build()

    private companion object {
        val LINK = Regex("https?://(www\\.)?(myanimelist\\.net|anilist\\.co)/(anime|manga|character|people|profile|forum|news|featured)/[^\\s\"<>]+")
    }
}
