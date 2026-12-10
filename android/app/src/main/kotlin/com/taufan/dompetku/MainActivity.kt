package com.taufan.dompetku

import com.taufan.dompetku.notif.NotifBridge
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// local_auth (BiometricPrompt) butuh FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Listener notifikasi (catat otomatis, PRD §7.1) — ditulis sendiri, tanpa plugin.
        NotifBridge.register(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
