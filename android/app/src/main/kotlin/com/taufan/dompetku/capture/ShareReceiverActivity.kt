package com.taufan.dompetku.capture

import android.app.Activity
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import java.io.File
import java.util.concurrent.Executors

/**
 * Penerima Share Sheet (teks & gambar) tanpa tampilan — PRD §7.2.
 * Isi disalin di sini (izin baca content URI hanya untuk activity penerima):
 * teks → antrean [CaptureBridge]; gambar → `cacheDir/dompetku_share_*`
 * (disapu TempFiles kalau tertinggal; dihapus Dart setelah OCR). Lalu
 * MainActivity dibuka seperti dari ikon peluncur, jadi instans yang sudah
 * ada dipakai (bukan engine Flutter kedua di task aplikasi pengirim). Dart
 * memproses antrean setelah app tidak terkunci.
 */
class ShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val intent = intent
        if (savedInstanceState != null || intent == null || intent.action != Intent.ACTION_SEND ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        ) {
            openApp()
            return
        }
        val type = intent.type.orEmpty()
        if (type.startsWith("image/")) {
            val uri = streamUri(intent)
            // Hanya content:// milik app lain (lihat SharePolicy).
            if (uri == null || !SharePolicy.isAllowedImageUri(uri.scheme, uri.authority, packageName)) {
                CaptureBridge.addSharedError()
                openApp()
                return
            }
            // Salin di thread latar; activity baru ditutup setelah selesai
            // supaya izin URI masih berlaku selama menyalin.
            worker.execute {
                val path = copyImage(uri, type)
                if (path != null) CaptureBridge.addSharedImage(path) else CaptureBridge.addSharedError()
                runOnUiThread { openApp() }
            }
            return
        }
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()
        if (text.isNullOrEmpty()) CaptureBridge.addSharedError() else CaptureBridge.addSharedText(text.take(MAX_TEXT))
        openApp()
    }

    @Suppress("DEPRECATION")
    private fun streamUri(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    /** Salin gambar ke cache app; null kalau gagal / kebesaran. */
    private fun copyImage(uri: Uri, type: String): String? {
        val ext = when (type) {
            "image/png" -> "png"
            "image/webp" -> "webp"
            else -> "jpg"
        }
        val file = File(cacheDir, "dompetku_share_${System.currentTimeMillis()}.$ext")
        return try {
            val input = contentResolver.openInputStream(uri) ?: return null
            var total = 0L
            input.use { ins ->
                file.outputStream().use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = ins.read(buf)
                        if (n < 0) break
                        total += n
                        if (total > MAX_IMAGE_BYTES) throw IllegalStateException("gambar kebesaran")
                        out.write(buf, 0, n)
                    }
                }
            }
            // Tolak gambar rusak / terlalu besar (decode bounds saja, hemat memori).
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (!SharePolicy.isAllowedDimension(bounds.outWidth, bounds.outHeight)) {
                file.delete()
                return null
            }
            file.absolutePath
        } catch (e: Exception) {
            file.delete()
            null
        }
    }

    private fun openApp() {
        val launch = packageManager.getLaunchIntentForPackage(packageName)
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(launch)
            } catch (e: Exception) {
                // App tetap bisa dibuka manual; antrean share menunggu.
            }
        }
        finish()
    }

    companion object {
        private const val MAX_TEXT = 4000
        private const val MAX_IMAGE_BYTES = 20L * 1024 * 1024
        private val worker = Executors.newSingleThreadExecutor()
    }
}
