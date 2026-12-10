import 'package:drift/drift.dart';

import '../budget_period.dart';
import '../database.dart';
import 'settings_repository.dart';

/// Sumber data periode budget: pengaturan (tabel `settings`) + tanggal
/// pemasukan "Gaji". Perhitungan periodenya sendiri murni di
/// [BudgetPeriodResolver].
class BudgetPeriodRepository {
  BudgetPeriodRepository(this._db, {SettingsRepository? settings}) : _settings = settings ?? SettingsRepository(_db);
  final AppDatabase _db;
  final SettingsRepository _settings;

  /// Nama kategori pemasukan yang dikenali sebagai gaji (tanpa beda huruf).
  static const salaryCategoryName = 'gaji';

  /// Tanggal semua pemasukan berkategori pemasukan "Gaji" (urut naik).
  Selectable<DateTime> _salaryDates() {
    final t = _db.transactions;
    final c = _db.categories;
    final q = _db.selectOnly(t).join([innerJoin(c, c.id.equalsExp(t.categoryId), useColumns: false)])
      ..addColumns([t.date])
      ..where(t.type.equalsValue(TxType.income) &
          c.type.equalsValue(TxType.income) &
          c.name.trim().lower().equals(salaryCategoryName))
      ..orderBy([OrderingTerm.asc(t.date)]);
    return q.map((r) => r.read(t.date)!);
  }

  Future<List<DateTime>> getSalaryDates() => _salaryDates().get();

  /// Resolver periode untuk [today] (sekali ambil).
  Future<BudgetPeriodResolver> getResolver(DateTime today) async => BudgetPeriodResolver(
        settings: await _settings.getBudgetPeriodSettings(),
        salaryDates: await getSalaryDates(),
        today: today,
      );

  /// Resolver periode realtime: emit ulang hanya jika pengaturan periode
  /// atau tanggal gaji berubah (transaksi lain tidak memicu emit).
  Stream<BudgetPeriodResolver> watchResolver(DateTime today) => _db
      .customSelect('SELECT 1', readsFrom: {_db.settings, _db.transactions, _db.categories})
      .watch()
      .asyncMap((_) => getResolver(today))
      .distinct();

  /// Periode berjalan, realtime.
  Stream<BudgetPeriod> watchCurrentPeriod(DateTime today) => watchResolver(today).map((r) => r.current).distinct();
}
