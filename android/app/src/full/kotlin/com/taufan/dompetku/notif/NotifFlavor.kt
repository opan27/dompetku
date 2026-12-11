package com.taufan.dompetku.notif

import android.content.ComponentName
import android.content.Context

/** Flavor full: listener notifikasi tersedia (PRD §7.1). */
object NotifFlavor {
    const val LISTENER_AVAILABLE = true

    fun listenerComponent(ctx: Context): ComponentName? =
        ComponentName(ctx, DompiNotificationListener::class.java)
}
