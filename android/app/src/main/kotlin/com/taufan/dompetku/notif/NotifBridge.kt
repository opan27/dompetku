package com.taufan.dompetku.notif

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * MethodChannel `dompetku/notif` + EventChannel `dompetku/notif/events`.
 * Di flavor lite ([NotifFlavor.LISTENER_AVAILABLE] false) semua fitur listener
 * no-op: izin selalu false, antrean kosong, sakelar & paket diabaikan,
 * daftar aplikasi kosong; `clearAll` tetap membersihkan prefs & file.
 * Event hanya "ping" (ada notifikasi baru); isinya diambil Dart lewat
 * `peekQueue` lalu dihapus dengan `ackQueue` setelah tersimpan di DB.
 */
object NotifBridge {
    private const val METHODS = "dompetku/notif"
    private const val EVENTS = "dompetku/notif/events"
    private const val ICON_PX = 96

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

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

    /** Dipanggil listener; aman walau engine Flutter tidak hidup. */
    fun ping() {
        main.post { sink?.success(System.currentTimeMillis()) }
    }

    private fun handle(ctx: Context, call: MethodCall, result: MethodChannel.Result) {
        if (!NotifFlavor.LISTENER_AVAILABLE) {
            handleLite(ctx, call, result)
            return
        }
        when (call.method) {
            "isAvailable" -> result.success(true)
            "isPermissionGranted" -> result.success(isPermissionGranted(ctx))
            "openPermissionSettings" -> {
                val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    ctx.startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("unavailable", "Pengaturan akses notifikasi tidak bisa dibuka", null)
                }
            }
            "setWatchedPackages" -> {
                val list = call.argument<List<String>>("packages") ?: emptyList()
                NotifStore.setWatchedPackages(ctx, list)
                result.success(null)
            }
            "setEnabled" -> {
                NotifStore.setEnabled(ctx, call.argument<Boolean>("enabled") ?: false)
                result.success(null)
            }
            "peekQueue" -> background(result) { NotifStore.peek(ctx) }
            "ackQueue" -> {
                val ids = (call.argument<List<Any?>>("ids") ?: emptyList()).mapNotNull { (it as? Number)?.toLong() }
                background(result) { NotifStore.ack(ctx, ids); null }
            }
            "clearAll" -> background(result) { NotifStore.clearAll(ctx); null }
            "getInstalledApps" -> background(result) { installedApps(ctx) }
            "getAppIcon" -> {
                val pkg = call.argument<String>("packageName")
                if (pkg == null) result.success(null) else background(result) { appIcon(ctx, pkg) }
            }
            else -> result.notImplemented()
        }
    }

    /** Flavor lite: tanpa listener. */
    private fun handleLite(ctx: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable", "isPermissionGranted" -> result.success(false)
            "openPermissionSettings" ->
                result.error("unavailable", "Catat otomatis dari notifikasi tidak ada di versi ini", null)
            "setWatchedPackages", "setEnabled", "ackQueue" -> result.success(null)
            "peekQueue", "getInstalledApps" -> result.success(emptyList<Any>())
            "getAppIcon" -> result.success(null)
            "clearAll" -> background(result) { NotifStore.clearAll(ctx); null }
            else -> result.notImplemented()
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("failed", e.message, null) }
            }
        }
    }

    private fun isPermissionGranted(ctx: Context): Boolean {
        val flat = Settings.Secure.getString(ctx.contentResolver, "enabled_notification_listeners") ?: return false
        val mine = NotifFlavor.listenerComponent(ctx) ?: return false
        return flat.split(":").any { ComponentName.unflattenFromString(it) == mine }
    }

    /** Aplikasi dengan ikon peluncur (lewat `<queries>` MAIN/LAUNCHER, bukan QUERY_ALL_PACKAGES). */
    @Suppress("DEPRECATION")
    private fun installedApps(ctx: Context): List<Map<String, String>> {
        val pm = ctx.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(intent, 0)
            .map { it.activityInfo.packageName to it.loadLabel(pm).toString() }
            .filter { it.first != ctx.packageName }
            .distinctBy { it.first }
            .sortedBy { it.second.lowercase() }
            .map { mapOf("packageName" to it.first, "label" to it.second) }
    }

    private fun appIcon(ctx: Context, pkg: String): ByteArray? {
        val drawable = try {
            ctx.packageManager.getApplicationIcon(pkg)
        } catch (e: PackageManager.NameNotFoundException) {
            return null
        }
        val bmp = Bitmap.createBitmap(ICON_PX, ICON_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        drawable.setBounds(0, 0, ICON_PX, ICON_PX)
        drawable.draw(canvas)
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        bmp.recycle()
        return out.toByteArray()
    }
}
