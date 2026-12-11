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
/// - Instalasi baru (belum ada PIN) → Intro + nama panggilan dulu, baru
///   Buat PIN (PRD §6.1). Status PIN diketahui dari [PinController] lewat
///   [setHasPin]; status "intro sudah dilewati" hanya di memori, jadi kalau app
///   ditutup sebelum PIN dibuat, Intro muncul lagi.
class AppLockController extends ChangeNotifier {
  AppLockController(this._now, {bool locked = true, bool introDone = false})
      : _locked = locked,
        _introDone = introDone;

  /// Lama di background sebelum app dikunci lagi.
  static const autoLockAfter = Duration(seconds: 60);

  final DateTime Function() _now;
  bool _locked;
  DateTime? _backgroundAt;
  String? _returnTo;

  /// null = belum dicek; false = instalasi baru (belum ada PIN).
  bool? _hasPin;
  bool _introDone;

  bool get isLocked => _locked;

  /// Belum ada PIN → alur pertama kali (Intro → nama → Buat PIN).
  bool get needsSetup => _hasPin == false;

  /// Intro & nama panggilan sudah dilewati di sesi ini → /lock boleh tampil
  /// (mode Buat PIN) tanpa dialihkan ke Intro.
  bool get introDone => _introDone;

  /// Dipanggil saat status PIN diketahui / berubah (PIN baru dibuat).
  void setHasPin(bool value) {
    if (_hasPin == value) return;
    _hasPin = value;
    notifyListeners();
  }

  /// Langkah nama panggilan selesai / dilewati → lanjut Buat PIN.
  void finishIntro() => _introDone = true;

  /// Setelah "Hapus semua data": kembali seperti instalasi baru (terkunci,
  /// belum ada PIN, Intro belum dilewati) → router mengalihkan ke Intro.
  void resetForFreshInstall() {
    _hasPin = false;
    _introDone = false;
    _locked = true;
    _returnTo = null;
    _backgroundAt = null;
    notifyListeners();
  }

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
