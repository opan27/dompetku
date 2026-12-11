// Logika "Hapus semua data" di Akun (PRD §6.11): kata konfirmasi, jalankan
// DataWipeService, lalu kembalikan app ke alur instalasi baru.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/data_wipe_service.dart';
import '../lock/app_lock_controller.dart';

/// Kata yang wajib diketik persis sebelum tombol hapus aktif.
const wipeConfirmWord = 'HAPUS';

/// Tombol hapus aktif hanya kalau teksnya persis [wipeConfirmWord].
bool canConfirmWipe(String text) => text == wipeConfirmWord;

/// Data utama (DB/PIN) gagal dihapus → tetap di Akun, boleh coba lagi.
const wipeFailedMessage = 'Waduh, data gagal dihapus semua. Coba lagi ya.';

/// Data sudah bersih tapi langkah kecil (notifikasi/pengingat/file) gagal.
const wipePartialMessage = 'Data udah dihapus, tapi ada sisa notifikasi/pengingat/file yang gagal dibersihkan. Nggak bahaya kok.';

/// Langkah yang gagal membuat app TIDAK boleh dianggap bersih: DB masih
/// berisi data, atau PIN lama masih tersimpan.
bool wipeBlocked(Set<WipeStep> failed) =>
    failed.contains(WipeStep.database) || failed.contains(WipeStep.secureStorage);

final dataWipeControllerProvider = Provider((ref) => DataWipeController(ref));

class DataWipeController {
  DataWipeController(this._ref);
  final Ref _ref;

  /// Hapus semuanya. Mengembalikan langkah yang gagal (kosong = beres).
  Future<Set<WipeStep>> wipe() => _ref.read(dataWipeServiceProvider).wipeAll();

  /// Kunci app & arahkan ke Intro → nama panggilan → Buat PIN, seperti
  /// instalasi baru. Panggil setelah sheet konfirmasi ditutup.
  void restartFresh() => _ref.read(appLockProvider).resetForFreshInstall();
}
