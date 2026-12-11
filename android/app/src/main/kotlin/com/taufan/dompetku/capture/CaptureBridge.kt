package com.taufan.dompetku.capture

import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Pengganti catat otomatis di flavor lite (juga ada di full) — PRD §7.2.
 * MethodChannel `dompetku/capture` + EventChannel `dompetku/capture/events`:
 * - `clipboardPeek`: info clipboard dari ClipDescription SAJA (tanpa membaca
 *   isi → tidak memicu toast Android 12+ "… menempel dari papan klip").
 * - `clipboardRead`: baca isi teks (dipanggil Dart hanya bila timestamp baru).
 * - `takeShares`: ambil & kosongkan antrean item Share Sheet
 *   (lihat [ShareReceiverActivity]); event = "ping" ada share baru.
 * Semua lokal, tanpa jaringan.
 */
object CaptureBridge {
    private const val METHODS = "dompetku/capture"
    private const val EVENTS = "dompetku/capture/events"

    /** = ClipDescription.EXTRA_IS_SENSITIVE (konstanta API 33). */
    private const val EXTRA_IS_SENSITIVE = "android.content.extra.IS_SENSITIVE"

    private val main = Handler(Looper.getMainLooper())
    private val lock = Any()
    private val pending = mutableListOf<Map<String, Any?>>()

    @Volatile
    private var sink: EventChannel.EventSink? = null

    fun register(context: Context, messenger: BinaryMessenger) {
        val ctx = context.applicationContext
        MethodChannel(messenger, METHODS).setMethodCallHandler { call, result -> handle(ctx, call, result) }
        EventChannel(messenger, EVENTS).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })
    }

    /** Dari [ShareReceiverActivity]: teks yang dibagikan. */
    fun addSharedText(text: String) = add(mapOf("type" to "text", "text" to text))

    /** Dari [ShareReceiverActivity]: salinan gambar di cache app. */
    fun addSharedImage(path: String) = add(mapOf("type" to "image", "path" to path))

    /** Share diterima tapi isinya tidak bisa dibaca (gambar gagal disalin, dll). */
    fun addSharedError() = add(mapOf("type" to "error"))

    private fun add(item: Map<String, Any?>) {
        synchronized(lock) {
            pending.add(item)
            // Batas wajar; yang terlama dibuang.
            while (pending.size > 20) pending.removeAt(0)
        }
        main.post { sink?.success(System.currentTimeMillis()) }
    }

    private fun take(): List<Map<String, Any?>> = synchronized(lock) {
        val list = pending.toList()
        pending.clear()
        list
    }

    private fun handle(ctx: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "clipboardPeek" -> result.success(peek(ctx))
            "clipboardRead" -> result.success(read(ctx))
            "takeShares" -> result.success(take())
            else -> result.notImplemented()
        }
    }

    private fun clipboard(ctx: Context) = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager

    /**
     * `hasText`, `stamp` (ms, API 26+; null di bawahnya), `sensitive`
     * (EXTRA_IS_SENSITIVE, API 24+; mis. password/OTP dari pengelola sandi).
     * Android 10+: null kalau app tidak sedang fokus (clipboard ditolak sistem).
     */
    private fun peek(ctx: Context): Map<String, Any?>? {
        val cm = clipboard(ctx) ?: return null
        return try {
            val desc = cm.primaryClipDescription ?: return mapOf("hasText" to false)
            val hasText = desc.hasMimeType("text/*")
            val stamp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) desc.timestamp else null
            // Penanda sensitif dibaca di semua API (pengelola sandi memasangnya
            // juga di Android lama); getExtras() ada sejak API 24.
            val sensitive = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                desc.extras?.getBoolean(EXTRA_IS_SENSITIVE) == true
            mapOf("hasText" to hasText, "stamp" to stamp, "sensitive" to sensitive)
        } catch (e: Exception) {
            null
        }
    }

    private fun read(ctx: Context): String? {
        val cm = clipboard(ctx) ?: return null
        return try {
            val clip = cm.primaryClip ?: return null
            if (clip.itemCount == 0) return null
            val item = clip.getItemAt(0)
            // Hanya teks biasa; coerceToText bisa membuka content URI / intent.
            item.text?.toString()
        } catch (e: Exception) {
            null
        }
    }
}
