package com.taufan.dompetku.notif

import android.content.Context
import org.json.JSONObject
import java.io.File

/**
 * Penyimpanan milik listener notifikasi (bukan plugin): pengaturan di
 * SharedPreferences "dompetku_notif" dan antrean notifikasi tertangkap di
 * file JSON-lines (filesDir/notif_queue.jsonl). Antrean bertahan walau
 * Flutter engine mati; Dart mengurasnya lewat MethodChannel `drainQueue`.
 * Semua data hanya di HP.
 */
object NotifStore {
    private const val PREFS = "dompetku_notif"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_PACKAGES = "packages"
    private const val QUEUE_FILE = "notif_queue.jsonl"

    /** Batas antrean; yang terlama dibuang kalau penuh. */
    const val MAX_QUEUE = 500

    private val lock = Any()

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_ENABLED, false)

    fun setEnabled(ctx: Context, enabled: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_ENABLED, enabled).apply()
        // Dimatikan → buang yang belum sempat diambil.
        if (!enabled) synchronized(lock) { queueFile(ctx).delete() }
    }

    fun watchedPackages(ctx: Context): Set<String> =
        prefs(ctx).getStringSet(KEY_PACKAGES, emptySet()) ?: emptySet()

    fun setWatchedPackages(ctx: Context, packages: Collection<String>) {
        // Salin ke set baru: set dari getStringSet tidak boleh diubah.
        prefs(ctx).edit().putStringSet(KEY_PACKAGES, HashSet(packages)).apply()
    }

    private fun queueFile(ctx: Context) = File(ctx.filesDir, QUEUE_FILE)

    fun append(ctx: Context, entry: JSONObject) {
        synchronized(lock) {
            val file = queueFile(ctx)
            val lines = if (file.exists()) file.readLines().filter { it.isNotBlank() }.toMutableList() else mutableListOf()
            lines.add(entry.toString())
            val kept = if (lines.size > MAX_QUEUE) lines.subList(lines.size - MAX_QUEUE, lines.size) else lines
            val tmp = File(ctx.filesDir, "$QUEUE_FILE.tmp")
            tmp.writeText(kept.joinToString("\n", postfix = "\n"))
            if (!tmp.renameTo(file)) {
                file.writeText(tmp.readText())
                tmp.delete()
            }
        }
    }

    /** Ambil semua entri lalu kosongkan antrean. */
    fun drain(ctx: Context): List<Map<String, Any?>> {
        synchronized(lock) {
            val file = queueFile(ctx)
            if (!file.exists()) return emptyList()
            val out = file.readLines().filter { it.isNotBlank() }.mapNotNull { line ->
                try {
                    val o = JSONObject(line)
                    mapOf(
                        "packageName" to o.optString("packageName"),
                        "title" to o.optString("title"),
                        "body" to o.optString("body"),
                        "postedAt" to o.optLong("postedAt"),
                        "key" to o.optString("key"),
                    )
                } catch (e: Exception) {
                    null // baris rusak dilewati
                }
            }
            file.delete()
            return out
        }
    }
}
