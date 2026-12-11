import '../budget_period.dart';
import '../database.dart';
import '../models.dart';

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

  /// Mode periode budget: nama [BudgetPeriodMode] (`fixedDay`,
  /// `lastWorkday`, `salary`). Belum diset = `salary` (default PRD).
  static const budgetPeriodMode = 'budgetPeriodMode';

  /// Tanggal mulai periode untuk mode tanggal tetap (1–28).
  static const budgetPeriodDay = 'budgetPeriodDay';

  /// Hash SHA-256 teks clipboard terakhir yang sudah diproses (PRD §7.2):
  /// teks yang sama tidak ditawarkan lagi walau diabaikan.
  static const captureClipHash = 'captureClipHash';

  /// Timestamp ClipDescription (Android 8+) clipboard terakhir yang sudah
  /// dilihat; sama → isi tidak dibaca lagi (hindari toast Android 12+).
  static const captureClipStamp = 'captureClipStamp';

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

  // ─── Periode budget ────────────────────────────────────────────────────
  /// Pengaturan periode budget; nilai kosong/rusak → default (gaji, tgl 1).
  Future<BudgetPeriodSettings> getBudgetPeriodSettings() async => _toPeriodSettings(
        await getString(SettingKeys.budgetPeriodMode),
        await getString(SettingKeys.budgetPeriodDay),
      );

  /// Versi realtime [getBudgetPeriodSettings].
  Stream<BudgetPeriodSettings> watchBudgetPeriodSettings() => (_db.select(_db.settings)
        ..where((s) => s.key.isIn([SettingKeys.budgetPeriodMode, SettingKeys.budgetPeriodDay])))
      .watch()
      .map((rows) {
        String? read(String k) => rows.where((r) => r.key == k).firstOrNull?.value;
        return _toPeriodSettings(read(SettingKeys.budgetPeriodMode), read(SettingKeys.budgetPeriodDay));
      })
      .distinct();

  Future<void> setBudgetPeriodMode(BudgetPeriodMode mode) => setString(SettingKeys.budgetPeriodMode, mode.name);

  /// Simpan tanggal mulai mode tanggal tetap. Di luar 1–28 ditolak
  /// ([InvalidInputException], pesan siap tampil).
  Future<void> setBudgetPeriodDay(int day) async {
    if (day < BudgetPeriodSettings.minDay || day > BudgetPeriodSettings.maxDay) {
      throw const InvalidInputException('Tanggal mulai periode harus 1 sampai 28 ya.');
    }
    await setInt(SettingKeys.budgetPeriodDay, day);
  }

  /// Simpan mode + tanggal sekaligus (atomik).
  Future<void> setBudgetPeriodSettings(BudgetPeriodSettings s) => _db.transaction(() async {
        await setBudgetPeriodMode(s.mode);
        await setBudgetPeriodDay(s.day);
      });

  static BudgetPeriodSettings _toPeriodSettings(String? mode, String? day) => BudgetPeriodSettings(
        mode: BudgetPeriodMode.values.where((m) => m.name == mode).firstOrNull ?? BudgetPeriodMode.salary,
        day: _toInt(day) ?? 1,
      );

  static bool? _toBool(String? v) => switch (v) {
        'true' => true,
        'false' => false,
        _ => null,
      };

  static int? _toInt(String? v) => v == null ? null : int.tryParse(v);
}
