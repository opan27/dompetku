// Logika layar Catat otomatis (PRD §6.11, §7.1, T-33): status izin akses
// notifikasi, daftar aplikasi terpasang + ikon (dimuat malas), sakelar
// catat otomatis & rekam, sumber aplikasi ↔ dompet, export/hapus rekaman.
// Pengiriman paket & sakelar ke listener native dikerjakan
// notifIngestRunnerProvider (lib/services/notif/notif_ingest.dart).
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show Uint8List;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/database.dart';
import '../../data/providers.dart';
import '../../services/backup_gateways.dart';
import '../../services/notif/notif_listener_service.dart';
import '../../services/temp_files.dart';

// ─── Provider ────────────────────────────────────────────────────────────

/// false di iOS/web/desktop → layar hanya berisi pesan "cuma ada di Android".
final autoCaptureSupportedProvider = Provider<bool>((ref) => ref.watch(notifListenerServiceProvider).isSupported);

/// Akses notifikasi sudah diizinkan? Invalidate saat app kembali dibuka.
final notifPermissionProvider = FutureProvider.autoDispose<bool>((ref) async {
  try {
    return await ref.watch(notifListenerServiceProvider).isPermissionGranted();
  } catch (_) {
    return false;
  }
});

/// Aplikasi terpasang berikon peluncur (urut nama).
final installedAppsProvider = FutureProvider.autoDispose<List<InstalledApp>>(
    (ref) => ref.watch(notifListenerServiceProvider).getInstalledApps());

/// Ikon satu aplikasi (PNG); dimuat saat barisnya tampil saja.
final appIconProvider = FutureProvider.autoDispose.family<Uint8List?, String>((ref, pkg) async {
  try {
    return await ref.watch(notifListenerServiceProvider).getAppIcon(pkg);
  } catch (_) {
    return null;
  }
});

final autoCaptureOnProvider = Provider.autoDispose<bool>(
    (ref) => ref.watch(settingBoolProvider(SettingKeys.autoCaptureEnabled)).valueOrNull ?? false);

final notifRecordOnProvider = Provider.autoDispose<bool>(
    (ref) => ref.watch(settingBoolProvider(SettingKeys.notifRecordEnabled)).valueOrNull ?? false);

/// Folder file sementara (export .txt). Override di test.
final notifTempDirProvider = Provider<Future<Directory> Function()>((_) => getTemporaryDirectory);

/// Teks pencarian di daftar aplikasi.
final appSearchProvider = StateProvider.autoDispose<String>((_) => '');

/// Daftar aplikasi terpasang yang cocok dengan pencarian (label/paket).
final filteredAppsProvider = Provider.autoDispose<AsyncValue<List<InstalledApp>>>((ref) {
  final q = ref.watch(appSearchProvider).trim().toLowerCase();
  return ref.watch(installedAppsProvider).whenData((apps) => q.isEmpty
      ? apps
      : [
          for (final a in apps)
            if (a.label.toLowerCase().contains(q) || a.packageName.toLowerCase().contains(q)) a,
        ]);
});

// ─── Tampilan ────────────────────────────────────────────────────────────

/// Huruf awal nama aplikasi (cadangan kalau ikon tidak ada).
String appInitial(String label) {
  final t = label.trim();
  return t.isEmpty ? '?' : t.substring(0, 1).toUpperCase();
}

/// "Masuk ke dompet BCA" / "Belum dipetakan ke dompet".
String sourceWalletLine(NotifSource s, List<WalletWithBalance> wallets) {
  if (s.walletId == null) return 'Belum dipetakan ke dompet';
  for (final w in wallets) {
    if (w.id == s.walletId) return 'Masuk ke dompet ${w.name}';
  }
  return 'Dompetnya udah nggak ada, pilih lagi ya';
}

/// Tebak dompet dari nama aplikasi: dompet yang namanya ada di label
/// aplikasi (mis. "myBCA" → BCA), nama terpanjang menang. null = tidak ada.
int? guessWalletFor(String appLabel, List<WalletWithBalance> wallets) {
  final label = appLabel.toLowerCase();
  WalletWithBalance? best;
  for (final w in wallets) {
    final name = w.name.trim().toLowerCase();
    if (name.length < 3 || !label.contains(name)) continue;
    if (best == null || name.length > best.name.trim().length) best = w;
  }
  return best?.id;
}

// ─── Aksi ────────────────────────────────────────────────────────────────

final autoCaptureControllerProvider = Provider((ref) => AutoCaptureController(ref));

class AutoCaptureController {
  AutoCaptureController(this._ref);
  final Ref _ref;

  NotifRepository get _repo => _ref.read(notifRepositoryProvider);
  SettingsRepository get _settings => _ref.read(settingsRepositoryProvider);
  NotifListenerService get _listener => _ref.read(notifListenerServiceProvider);

  Future<void> openPermissionSettings() async {
    try {
      await _listener.openPermissionSettings();
    } catch (e) {
      debugPrint('Buka pengaturan akses notifikasi gagal: $e');
    }
  }

  /// Sakelar "Catat otomatis". Mengembalikan pesan snackbar.
  Future<String> setAutoCapture(bool on) async {
    await _settings.setBool(SettingKeys.autoCaptureEnabled, on);
    if (!on) return 'Catat otomatis dimatikan.';
    final granted = await _ref.read(notifPermissionProvider.future);
    return granted
        ? 'Sip! Notifikasi transaksi bakal jadi draft di Beranda.'
        : 'Nyala! Tinggal izinkan akses notifikasi dulu ya.';
  }

  Future<void> setRecord(bool on) => _settings.setBool(SettingKeys.notifRecordEnabled, on);

  /// Tambah aplikasi ke daftar (dompet ditebak dari nama). Pesan snackbar.
  /// Sudah ada di daftar → tidak diubah sama sekali (pemetaan dompet & sakelar
  /// pilihan user tetap).
  Future<String> addSource(InstalledApp app, List<WalletWithBalance> wallets) async {
    try {
      if (await _sourceExists(app.packageName)) return '${app.label} udah ada di daftar.';
      await _repo.upsertSource(
          packageName: app.packageName, appLabel: app.label, walletId: guessWalletFor(app.label, wallets));
      return '${app.label} ditambah.';
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<bool> _sourceExists(String packageName) async {
    final db = _ref.read(dbProvider);
    final row = await (db.select(db.notifSources)..where((s) => s.packageName.equals(packageName.trim())))
        .getSingleOrNull();
    return row != null;
  }

  /// Petakan sumber ke dompet. Pesan error atau null.
  Future<String?> setWallet(String packageName, int? walletId) async {
    try {
      await _repo.setSourceWallet(packageName, walletId);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<void> setSourceEnabled(String packageName, bool on) => _repo.setSourceEnabled(packageName, on);

  Future<void> removeSource(String packageName) => _repo.removeSource(packageName);

  /// Urungkan hapus sumber.
  Future<void> restoreSource(NotifSource s) async {
    try {
      await _repo.upsertSource(
          packageName: s.packageName, appLabel: s.appLabel, walletId: s.walletId, enabled: s.enabled);
    } on DataException {
      // Dompetnya sudah dihapus → kembalikan tanpa pemetaan.
      await _repo.upsertSource(packageName: s.packageName, appLabel: s.appLabel, enabled: s.enabled);
    }
  }

  /// Tulis rekaman ke file .txt sementara lalu buka share sheet.
  /// Mengembalikan pesan snackbar (null = share sheet ditutup tanpa pesan).
  Future<String?> exportRecords() async {
    try {
      final text = await _repo.exportRecordsText();
      if (text.isEmpty) return 'Belum ada rekaman buat di-export.';
      final dir = await _ref.read(notifTempDirProvider)();
      final now = _ref.read(clockProvider)();
      String two(int v) => v.toString().padLeft(2, '0');
      final name = 'dompetku_rekaman_notif_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}.txt';
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      try {
        await file.writeAsString(text, flush: true);
        final outcome =
            await _ref.read(shareGatewayProvider).shareFile(file.path, mimeType: 'text/plain', subject: name);
        return outcome == ShareOutcome.shared ? 'Rekaman berhasil dibagikan.' : null;
      } finally {
        // Rekaman berisi isi notifikasi: jangan tertinggal di cache.
        await _ref.read(tempFilesProvider).delete(file.path);
      }
    } catch (e) {
      debugPrint('Export rekaman gagal: $e');
      return 'Waduh, export rekaman gagal. Coba lagi ya.';
    }
  }

  Future<void> clearRecords() => _repo.clearRecords();
}
