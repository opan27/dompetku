package com.taufan.dompetku.notif

import android.content.ComponentName
import android.content.Context

/**
 * Flavor lite: TIDAK ada NotificationListenerService (lolos Play Protect saat
 * sideload, PRD §7.2). NotifBridge tetap terdaftar tapi semua fitur listener
 * jadi no-op; clearAll tetap membersihkan sisa prefs/antrean (mis. pindahan
 * dari flavor full).
 */
object NotifFlavor {
    const val LISTENER_AVAILABLE = false

    @Suppress("UNUSED_PARAMETER")
    fun listenerComponent(ctx: Context): ComponentName? = null
}
