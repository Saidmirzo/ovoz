package uz.ovoz.ovoz

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import org.json.JSONObject

/** One Gemini API key saved by the user. */
data class ApiKey(val id: String, val name: String, val key: String)

/**
 * Settings are written by the Flutter side (shared_preferences, legacy store) as one JSON
 * string under "flutter.ovoz_settings". The native side only reads them.
 */
data class OvozSettings(
    val showResult: Boolean = true,
    val autoCopy: Boolean = true,
    val autoHideSec: Int = 8,
    val model: String = "gemini-3.5-flash",
    val haptics: Boolean = true,
    val script: String = "latin",
    val apostrophe: String = "simple",
    val saveAudio: Boolean = true,
    val keyFallback: Boolean = true,
    val bubbleSize: Int = 54,
    val idleOpacity: Double = 0.9,
    val keys: List<ApiKey> = emptyList(),
    val activeKeyId: String? = null,
) {
    /** Active key first, then the others (when fallback is enabled). */
    fun orderedKeys(): List<ApiKey> {
        val active = keys.firstOrNull { it.id == activeKeyId } ?: keys.firstOrNull()
        val rest = keys.filter { it.id != active?.id }
        return if (active == null) emptyList() else if (keyFallback) listOf(active) + rest else listOf(active)
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"
        private const val KEY = "flutter.ovoz_settings"

        fun load(ctx: Context): OvozSettings {
            val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
                ?: return DefaultKeys.load(ctx).let { seed ->
                    if (seed.isEmpty()) OvozSettings() else OvozSettings(keys = listOf(ApiKey("default", "Asosiy kalit", seed)), activeKeyId = "default")
                }
            return try {
                val j = JSONObject(raw)
                val arr = j.optJSONArray("keys")
                val keys = mutableListOf<ApiKey>()
                if (arr != null) for (i in 0 until arr.length()) {
                    val k = arr.getJSONObject(i)
                    keys.add(ApiKey(k.optString("id"), k.optString("name"), k.optString("key")))
                }
                OvozSettings(
                    showResult = j.optBoolean("showResult", true),
                    autoCopy = j.optBoolean("autoCopy", true),
                    autoHideSec = j.optInt("autoHideSec", 8),
                    model = j.optString("model", "gemini-3.5-flash"),
                    haptics = j.optBoolean("haptics", true),
                    script = j.optString("script", "latin"),
                    apostrophe = j.optString("apostrophe", "simple"),
                    saveAudio = j.optBoolean("saveAudio", true),
                    keyFallback = j.optBoolean("keyFallback", true),
                    bubbleSize = j.optInt("bubbleSize", 54),
                    idleOpacity = j.optDouble("idleOpacity", 0.9),
                    keys = keys,
                    activeKeyId = if (j.isNull("activeKeyId")) null else j.optString("activeKeyId"),
                )
            } catch (e: Exception) {
                OvozSettings()
            }
        }
    }
}

/** Same database file / schema as lib/core/history.dart (sqflite). */
class HistoryDb(ctx: Context) : SQLiteOpenHelper(ctx, "ovoz.db", null, 1) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(CREATE_SQL)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {}

    fun insert(
        text: String, durationMs: Long, model: String?, audioPath: String?,
        status: String, error: String?, latencyMs: Long,
    ): Long {
        val v = ContentValues().apply {
            put("created_at", System.currentTimeMillis())
            put("text", text)
            put("duration_ms", durationMs)
            put("model", model)
            put("audio_path", audioPath)
            put("status", status)
            put("error", error)
            put("source", "bubble")
            put("latency_ms", latencyMs)
        }
        return writableDatabase.insert("history", null, v)
    }

    fun update(id: Long, text: String, model: String?, status: String, error: String?, latencyMs: Long) {
        val v = ContentValues().apply {
            put("text", text); put("model", model); put("status", status)
            put("error", error); put("latency_ms", latencyMs)
        }
        writableDatabase.update("history", v, "id = ?", arrayOf(id.toString()))
    }

    companion object {
        const val CREATE_SQL = """CREATE TABLE IF NOT EXISTS history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at INTEGER NOT NULL,
            text TEXT NOT NULL DEFAULT '',
            duration_ms INTEGER NOT NULL DEFAULT 0,
            model TEXT,
            audio_path TEXT,
            status TEXT NOT NULL DEFAULT 'ok',
            error TEXT,
            source TEXT NOT NULL DEFAULT 'app',
            latency_ms INTEGER NOT NULL DEFAULT 0
        )"""
    }
}
