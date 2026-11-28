package uz.ovoz.ovoz

import android.content.Context

/** Seed key used only until the Flutter side has saved its own settings. Read from the bundled `assets/.env`. */
object DefaultKeys {
    fun load(ctx: Context): String = try {
        ctx.assets.open("flutter_assets/assets/.env").bufferedReader().useLines { lines ->
            lines.map { it.trim() }.firstOrNull { it.startsWith("GEMINI_API_KEY=") }
                ?.substringAfter("=")?.trim() ?: ""
        }
    } catch (e: Exception) { "" }
}
