package com.taufan.dompetku.capture

/**
 * Aturan keamanan Share Sheet (QA T-39), fungsi murni supaya mudah diuraikan:
 * - URI gambar hanya `content://` (bukan `file://` / skema lain → bisa dipakai
 *   membaca file privat app lewat path);
 * - authority milik app sendiri (`com.taufan.dompetku…`, mis. FileProvider
 *   share_plus / image_picker) ditolak → app lain tidak bisa menyuruh
 *   Dompetku membaca file privatnya sendiri;
 * - gambar maks [MAX_DIMENSION] px per sisi (decode bounds saja) supaya OCR
 *   tidak kehabisan memori.
 */
object SharePolicy {
    const val MAX_DIMENSION = 4096

    fun isAllowedImageUri(scheme: String?, authority: String?, ownPackage: String): Boolean {
        if (!"content".equals(scheme, ignoreCase = true)) return false
        val auth = authority?.trim()?.lowercase() ?: return false
        if (auth.isEmpty()) return false
        // Authority bisa berupa daftar "a;b" — tolak kalau salah satunya milik app.
        val own = ownPackage.lowercase()
        return auth.split(';').none { it.trim().startsWith(own) }
    }

    fun isAllowedDimension(width: Int, height: Int): Boolean =
        width in 1..MAX_DIMENSION && height in 1..MAX_DIMENSION
}
