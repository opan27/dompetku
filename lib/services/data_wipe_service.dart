// "Hapus semua data" (PRD §6.11): kembalikan HP ke kondisi instalasi baru.
// Urutan aman: hentikan sumber data baru dulu (notifikasi, antrean Share & pengingat),
// lalu kosongkan DB (setting catat otomatis/rekam & sumber ikut hilang, jadi
// runner tidak menyalakan listener lagi), lalu PIN di secure storage, lalu file sementara
// & folder foto struk.
// Tiap langkah dibungkus try/catch: satu gagal tidak menghentikan yang lain.
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../data/providers.dart';
import 'capture/capture_runner.dart';
import 'notif/notif_ingest.dart';
import 'notif/notif_listener_service.dart';
import 'ocr/receipt_photo_store.dart';
import 'pin_service.dart';
import 'reminders/reminder_service.dart';
import 'secure_store.dart';
import 'temp_files.dart';

/// Langkah hapus data, sesuai urutan eksekusi.
enum WipeStep {
  /// Listener notifikasi dimatikan, daftar paket, setelan & antrean native
  /// dikosongkan.
  notif,

  /// Antrean Share (native + menunggu buka kunci) & gambarnya dibuang;
  /// setelah DB kosong, clipboard saat ini ditandai sudah dilihat. Tidak
  /// memblokir langkah lain.
  capture,

  /// Semua pengingat terjadwal dibatalkan.
  reminders,

  /// Semua tabel dikosongkan lalu diisi dompet & kategori bawaan.
  database,

  /// PIN, salt, & state kunci di secure storage.
  secureStorage,

  /// File export/backup/rekaman di cache + sisa pulihkan + folder foto struk.
  files,
}

class DataWipeService {
  DataWipeService({
    required NotifListenerService notif,
    required Future<void> Function() clearNotif,
    required ReminderService reminders,
    required AppDatabase Function() database,
    required SecureStore secureStore,
    required PinService pin,
    required TempFiles tempFiles,
    Future<void> Function()? clearCapture,
    Future<void> Function()? rememberClipboard,
    ReceiptPhotoStore? photoStore,
  })  : _notif = notif,
        _photos = photoStore,
        _clearCapture = clearCapture,
        _rememberClipboard = rememberClipboard,
        _clearNotif = clearNotif,
        _reminders = reminders,
        _database = database,
        _store = secureStore,
        _pin = pin,
        _files = tempFiles;

  final NotifListenerService _notif;
  final Future<void> Function() _clearNotif;
  final ReminderService _reminders;
  final AppDatabase Function() _database;
  final SecureStore _store;
  final PinService _pin;
  final TempFiles _files;
  final Future<void> Function()? _clearCapture;
  final Future<void> Function()? _rememberClipboard;
  final ReceiptPhotoStore? _photos;

  /// Jalankan semua langkah. Mengembalikan langkah yang gagal (kosong =
  /// semua beres). Langkah DB gagal → secure storage & file tidak disentuh.
  /// Tidak pernah melempar.
  Future<Set<WipeStep>> wipeAll() async {
    final failed = <WipeStep>{};
    Future<void> run(WipeStep step, List<Future<void> Function()> actions) async {
      // Sub-aksi tetap dicoba semua walau ada yang gagal.
      for (final action in actions) {
        try {
          await action();
        } catch (e) {
          debugPrint('Hapus semua data, langkah ${step.name} gagal: $e');
          failed.add(step);
        }
      }
    }

    await run(WipeStep.notif, [
      // Antre di belakang ingest yang sedang jalan: listener native
      // dibersihkan (sakelar, paket, prefs, antrean) + rekaman di DB dihapus.
      _clearNotif,
      // Pengaman kalau clearAll native gagal diam-diam: listener tetap mati.
      () => _notif.setEnabled(false),
      () => _notif.setWatchedPackages(const []),
    ]);
    // Share yang belum diproses tidak boleh jadi draft "pengguna baru".
    if (_clearCapture != null) await run(WipeStep.capture, [_clearCapture]);
    await run(WipeStep.reminders, [_reminders.cancelAll]);
    await run(WipeStep.database, [() => _database().resetAllData()]);
    // DB gagal → BERHENTI: data masih ada, jadi PIN jangan dihapus (kalau
    // dihapus, siapa pun bisa bikin PIN baru dan melihat datanya).
    if (failed.contains(WipeStep.database)) return failed;
    // Setelah settings kosong: teks clipboard lama tidak ditawarkan lagi.
    if (_rememberClipboard != null) await run(WipeStep.capture, [_rememberClipboard]);
    await run(WipeStep.secureStorage, [
      () async {
        try {
          await _store.deleteAll();
        } catch (_) {
          // Cadangan: hapus kunci PIN satu per satu.
          await _pin.clear();
        }
      },
    ]);
    await run(WipeStep.files, [
      _files.sweep,
      _files.deleteRestoreLeftovers,
      if (_photos != null) _photos.deleteAll,
    ]);
    return failed;
  }

}

/// Override di test dengan service palsu.
final dataWipeServiceProvider = Provider<DataWipeService>((ref) => DataWipeService(
      notif: ref.watch(notifListenerServiceProvider),
      clearNotif: () => ref.read(notifIngestProvider).clearAll(),
      reminders: ref.watch(reminderServiceProvider),
      database: () => ref.read(dbProvider),
      secureStore: ref.watch(secureStoreProvider),
      pin: ref.watch(pinServiceProvider),
      tempFiles: ref.watch(tempFilesProvider),
      clearCapture: () => ref.read(captureRunnerProvider).clearAll(),
      rememberClipboard: () => ref.read(captureRunnerProvider).rememberClipboard(),
      photoStore: ref.watch(receiptPhotoStoreProvider),
    ));
