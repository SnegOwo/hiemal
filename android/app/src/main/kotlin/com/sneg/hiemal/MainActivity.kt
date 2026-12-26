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
        // Not every app shares a plain String.
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString().orEmpty()
        val about = intent.getCharSequenceExtra(Intent.EXTRA_SUBJECT)
            ?: intent.getCharSequenceExtra(Intent.EXTRA_TITLE)
        val link = page(text) ?: search(if ("://" in text) about?.toString().orEmpty() else text)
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

    private fun page(text: String): Uri? {
        OLD_LINK.find(text)?.let {
            return Uri.parse("https://myanimelist.net/${it.groupValues[1]}/${it.groupValues[2]}")
        }
        val link = LINK.find(text)?.value ?: return null
        return Uri.parse(if (link.startsWith("http")) link else "https://$link")
    }

    /** "Some Title · AniList" is a page about Some Title. */
    private fun search(words: String): Uri? {
        val title = words.trim().split(TITLE_END).first().take(80).trim()
        if (title.isEmpty()) return null
        return Uri.parse("https://myanimelist.net/search/" + Uri.encode(title))
    }

    /**
     * Flutter only passes the path of a link on when the app is already open.
     * AniList has its own ids, so the path has to say where it came from.
     */
    private fun marked(link: Uri): Uri =
        if (link.host?.endsWith("anilist.co") != true) link
        else link.buildUpon().path("/anilist" + link.path).build()

    private companion object {
        val LINK = Regex("(https?://)?(www\\.)?(myanimelist\\.net/(anime|manga|character|people|profile|forum|news|featured)|anilist\\.co/(anime|manga|character|staff|studio))/[^\\s\"<>]+")
        val OLD_LINK = Regex("myanimelist\\.net/(anime|manga|character|people)\\.php\\?id=(\\d+)")
        val TITLE_END = Regex("\\s[·|–—-]\\s|\\n")
    }
}
