import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_router.dart';
import '../../data/providers.dart';

/// Status kunci aplikasi (PRD §6.2).
///
/// - App baru dibuka → terkunci (mulai di /lock).
/// - App di background ≥ [autoLockAfter] lalu kembali → terkunci lagi.
/// - Router memakai controller ini sebagai `refreshListenable` + redirect:
///   selama terkunci, semua route diarahkan ke /lock (tombol back tidak bisa
///   melewati kunci karena tumpukan route diganti).
class AppLockController extends ChangeNotifier {
  AppLockController(this._now, {bool locked = true}) : _locked = locked;

  /// Lama di background sebelum app dikunci lagi.
  static const autoLockAfter = Duration(seconds: 60);

  final DateTime Function() _now;
  bool _locked;
  DateTime? _backgroundAt;
  String? _returnTo;

  bool get isLocked => _locked;

  /// Kunci sekarang (mis. auto-lock, atau nanti tombol "Kunci aplikasi").
  void lock() {
    if (_locked) return;
    _locked = true;
    notifyListeners();
  }

  /// Dipanggil redirect router saat mengalihkan [location] ke /lock.
  /// Hanya tab utama yang diingat: layar penuh (mis. /add) tidak punya
  /// shell di bawahnya, jadi setelah buka kunci lebih aman ke /home.
  void rememberLocation(String location) {
    if (AppRoutes.tabs.contains(location)) _returnTo = location;
  }

  /// Buka kunci. Mengembalikan route tujuan: tab terakhir sebelum dikunci,
  /// atau /home.
  String unlock() {
    final target = _returnTo ?? AppRoutes.home;
    _returnTo = null;
    _backgroundAt = null;
    if (_locked) {
      _locked = false;
      notifyListeners();
    }
    return target;
  }

  /// Panggil dari observer siklus hidup di root app.
  void handleLifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        // Catat saat pertama kali tidak terlihat (hidden → paused tidak menimpa).
        _backgroundAt ??= _now();
      case AppLifecycleState.resumed:
        final since = _backgroundAt;
        _backgroundAt = null;
        if (since != null && _now().difference(since) >= autoLockAfter) lock();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        // inactive: dialog sistem / sidik jari / tarik notifikasi → bukan background.
        break;
    }
  }
}

/// Satu-satunya kunci aplikasi. Jam dari [clockProvider] supaya bisa dites.
final appLockProvider = Provider<AppLockController>((ref) {
  final controller = AppLockController(() => ref.read(clockProvider)());
  ref.onDispose(controller.dispose);
  return controller;
});
