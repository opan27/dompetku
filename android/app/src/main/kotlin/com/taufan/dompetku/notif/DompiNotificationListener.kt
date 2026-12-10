package com.taufan.dompetku.notif

import android.app.Notification
import android.content.ComponentName
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONObject

/**
 * Listener notifikasi Dompetku (PRD §7.1). Hanya notifikasi dari paket yang
 * dipilih user (dan saat sakelar aktif) yang dicatat ke antrean lokal;
 * notifikasi lain diabaikan tanpa disimpan. Tidak ada jaringan.
 */
class DompiNotificationListener : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        try {
            handle(sbn)
        } catch (e: Exception) {
            // Jangan sampai listener crash karena notifikasi aneh.
        }
    }

    private fun handle(sbn: StatusBarNotification) {
        val ctx = applicationContext
        if (!NotifStore.isEnabled(ctx)) return
        val pkg = sbn.packageName ?: return
        if (pkg == ctx.packageName) return
        if (pkg !in NotifStore.watchedPackages(ctx)) return

        val n = sbn.notification ?: return
        // Notifikasi berjalan (musik, unduhan) & ringkasan grup bukan transaksi.
        if ((n.flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((n.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = n.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val big = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
        val body = if (!big.isNullOrEmpty()) big else text.orEmpty()
        if (title.isEmpty() && body.isEmpty()) return

        val entry = JSONObject()
            .put("packageName", pkg)
            .put("title", title)
            .put("body", body)
            .put("postedAt", sbn.postTime)
            .put("key", sbn.key)
        NotifStore.append(ctx, entry)
        NotifBridge.ping()
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        // Minta sistem menyambung ulang (mis. setelah proses dibunuh).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            requestRebind(ComponentName(this, DompiNotificationListener::class.java))
        }
    }
}
