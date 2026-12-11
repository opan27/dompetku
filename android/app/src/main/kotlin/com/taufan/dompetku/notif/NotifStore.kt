package com.taufan.dompetku.notif

import android.content.Context
import android.os.Build
import org.json.JSONObject
import java.io.File

/**
 * Penyimpanan milik listener notifikasi (bukan plugin): pengaturan di
 * SharedPreferences "dompetku_notif" dan antrean notifikasi tertangkap di
 * file JSON-lines (filesDir/notif_queue.jsonl). Antrean bertahan walau
 * Flutter engine mati. Semua data hanya di HP.
 *
 * Alur at-least-once (Q3-2): Dart `peekQueue` → simpan ke DB → `ackQueue`
 * id yang sudah beres. Entri hanya dihapus setelah di-ack, jadi app mati di
 * tengah proses tidak menghilangkan notifikasi; dobel dicegah dedupe di Dart.
 * Tiap peek menaikkan `attempts`; entri yang sudah [MAX_ATTEMPTS] kali
 * dikirim tanpa ack dibuang supaya satu notifikasi rusak tidak macet selamanya.
 */
object NotifStore {
    private const val PREFS = "dompetku_notif"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_PACKAGES = "packages"
    private const val KEY_SEQ = "seq"
    private const val QUEUE_FILE = "notif_queue.jsonl"

    /** Batas antrean; yang terlama dibuang kalau penuh. */
    const val MAX_QUEUE = 500

    /** Batas kirim ulang ke Dart untuk entri yang belum pernah di-ack. */
    const val MAX_ATTEMPTS = 5

    private val lock = Any()

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isEnabled(ctx: Context): Boolean = prefs(ctx).getBoolean(KEY_ENABLED, false)

    fun setEnabled(ctx: Context, enabled: Boolean) {
        prefs(ctx).edit().putBoolean(KEY_ENABLED, enabled).apply()
        // Dimatikan → buang yang belum sempat diambil.
        if (!enabled) synchronized(lock) { deleteQueueFiles(ctx) }
    }

    fun watchedPackages(ctx: Context): Set<String> =
        prefs(ctx).getStringSet(KEY_PACKAGES, emptySet()) ?: emptySet()

    fun setWatchedPackages(ctx: Context, packages: Collection<String>) {
        // Salin ke set baru: set dari getStringSet tidak boleh diubah.
        prefs(ctx).edit().putStringSet(KEY_PACKAGES, HashSet(packages)).apply()
    }

    /**
     * Hapus semua state notifikasi (untuk "Hapus semua data"): sakelar mati,
     * daftar paket kosong, SharedPreferences & file antrean dihapus.
     */
    fun clearAll(ctx: Context) {
        synchronized(lock) {
            // commit() supaya listener langsung melihat sakelar mati.
            prefs(ctx).edit().clear().putBoolean(KEY_ENABLED, false).commit()
            deleteQueueFiles(ctx)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                ctx.deleteSharedPreferences(PREFS)
            }
        }
    }

    private fun queueFile(ctx: Context) = File(ctx.filesDir, QUEUE_FILE)

    private fun deleteQueueFiles(ctx: Context) {
        queueFile(ctx).delete()
        File(ctx.filesDir, "$QUEUE_FILE.tmp").delete()
    }

    private fun nextId(ctx: Context): Long {
        val p = prefs(ctx)
        val id = p.getLong(KEY_SEQ, 0L) + 1
        p.edit().putLong(KEY_SEQ, id).commit()
        return id
    }

    private fun readEntries(ctx: Context): MutableList<JSONObject> {
        val file = queueFile(ctx)
        if (!file.exists()) return mutableListOf()
        return file.readLines().filter { it.isNotBlank() }.mapNotNull { line ->
            try {
                JSONObject(line)
            } catch (e: Exception) {
                null // baris rusak dilewati
            }
        }.toMutableList()
    }

    private fun writeEntries(ctx: Context, entries: List<JSONObject>) {
        val file = queueFile(ctx)
        if (entries.isEmpty()) {
            file.delete()
            return
        }
        val tmp = File(ctx.filesDir, "$QUEUE_FILE.tmp")
        tmp.writeText(entries.joinToString("\n", postfix = "\n") { it.toString() })
        if (!tmp.renameTo(file)) {
            file.writeText(tmp.readText())
            tmp.delete()
        }
    }

    fun append(ctx: Context, entry: JSONObject) {
        synchronized(lock) {
            val entries = readEntries(ctx)
            entries.add(entry.put("id", nextId(ctx)).put("attempts", 0))
            val kept = if (entries.size > MAX_QUEUE) entries.subList(entries.size - MAX_QUEUE, entries.size) else entries
            writeEntries(ctx, kept)
        }
    }

    /**
     * Semua entri (terlama dulu) TANPA menghapus antrean; `attempts` tiap
     * entri dinaikkan. Entri yang sudah [MAX_ATTEMPTS] kali dikirim dibuang.
     */
    fun peek(ctx: Context): List<Map<String, Any?>> {
        synchronized(lock) {
            val kept = mutableListOf<JSONObject>()
            for (o in readEntries(ctx)) {
                // Entri lama (sebelum ada id) diberi id sekarang.
                if (!o.has("id")) o.put("id", nextId(ctx))
                val attempts = o.optInt("attempts", 0)
                if (attempts >= MAX_ATTEMPTS) continue
                kept.add(o.put("attempts", attempts + 1))
            }
            writeEntries(ctx, kept)
            return kept.map { o ->
                mapOf(
                    "id" to o.optLong("id"),
                    "attempts" to o.optInt("attempts"),
                    "packageName" to o.optString("packageName"),
                    "title" to o.optString("title"),
                    "body" to o.optString("body"),
                    "postedAt" to o.optLong("postedAt"),
                    "key" to o.optString("key"),
                )
            }
        }
    }

    /** Hapus entri yang sudah tersimpan di Dart. */
    fun ack(ctx: Context, ids: Collection<Long>) {
        if (ids.isEmpty()) return
        synchronized(lock) {
            val set = ids.toHashSet()
            val entries = readEntries(ctx)
            val kept = entries.filter { !it.has("id") || it.optLong("id") !in set }
            if (kept.size != entries.size) writeEntries(ctx, kept)
        }
    }
}
