import '../database.dart';

/// Kunci preferensi di tabel `settings`.
abstract final class SettingKeys {
  static const bioEnabled = 'bioEnabled';
  static const autoCaptureEnabled = 'autoCaptureEnabled';

  /// Mode "Rekam notifikasi" (simpan teks mentah ke `notif_records`).
  static const notifRecordEnabled = 'notifRecordEnabled';
  static const billReminderEnabled = 'billReminderEnabled';
  static const theme = 'theme';
  static const streak = 'streak';

  /// Sembunyikan saldo di Beranda (tombol mata).
  static const hideBalance = 'hideBalance';

  /// Nama panggilan dari onboarding.
  static const nickname = 'nickname';

  /// Waktu backup terakhir yang berhasil dibagikan (epoch ms).
  static const lastBackupAt = 'lastBackupAt';

  /// Id dompet "Celengan" (tujuan transfer setoran target), dibuat otomatis.
  static const celenganWalletId = 'celenganWalletId';

  /// Awalan kunci tautan setoran target → transaksi transfer Celengan.
  static const goalDepositTxPrefix = 'goalDepositTx.';

  /// Kunci tautan setoran [depositId] → id transaksi transfernya.
  static String goalDepositTx(int depositId) => '$goalDepositTxPrefix$depositId';
}

/// Preferensi key-value. Nilai disimpan sebagai teks; getter bertipe
/// mengembalikan null jika kunci belum ada atau formatnya tidak cocok.
class SettingsRepository {
  SettingsRepository(this._db);
  final AppDatabase _db;

  // ─── String ────────────────────────────────────────────────────────────
  Future<String?> getString(String key) async =>
      (await (_db.select(_db.settings)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Stream<String?> watchString(String key) =>
      (_db.select(_db.settings)..where((s) => s.key.equals(key))).watchSingleOrNull().map((s) => s?.value).distinct();

  Future<void> setString(String key, String value) =>
      _db.into(_db.settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Future<void> remove(String key) => (_db.delete(_db.settings)..where((s) => s.key.equals(key))).go();

  // ─── Bool ──────────────────────────────────────────────────────────────
  Future<bool?> getBool(String key) async => _toBool(await getString(key));
  Stream<bool?> watchBool(String key) => watchString(key).map(_toBool);
  Future<void> setBool(String key, bool value) => setString(key, value ? 'true' : 'false');

  // ─── Int ───────────────────────────────────────────────────────────────
  Future<int?> getInt(String key) async => _toInt(await getString(key));
  Stream<int?> watchInt(String key) => watchString(key).map(_toInt);
  Future<void> setInt(String key, int value) => setString(key, value.toString());

  static bool? _toBool(String? v) => switch (v) {
        'true' => true,
        'false' => false,
        _ => null,
      };

  static int? _toInt(String? v) => v == null ? null : int.tryParse(v);
}
