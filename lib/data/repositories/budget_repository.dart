import 'package:drift/drift.dart';

import '../business_rules.dart';
import '../database.dart';
import '../models.dart';

/// Budget per kategori per bulan (`yyyy-MM`) beserta total terpakai.
class BudgetRepository {
  BudgetRepository(this._db);
  final AppDatabase _db;

  /// Budget bulan [month] (`yyyy-MM`) + total pengeluaran kategorinya.
  /// [today] dipakai untuk hitung sisa per hari (dipanggil ulang tiap emit).
  /// Urut: status terburuk dulu, lalu persen terpakai terbesar.
  Stream<List<BudgetUsage>> watchBudgets(
    String month, {
    DateTime Function() today = DateTime.now,
  }) {
    final range = monthRange(parseMonthKey(month));
    final b = _db.budgets;
    final c = _db.categories;
    final t = _db.transactions;
    final spent = t.amount.sum();
    final q = _db.select(b).join([
      innerJoin(c, c.id.equalsExp(b.categoryId)),
      leftOuterJoin(
        t,
        t.categoryId.equalsExp(b.categoryId) &
            t.type.equalsValue(TxType.expense) &
            t.date.isBiggerOrEqualValue(range.start) &
            t.date.isSmallerThanValue(range.end),
        useColumns: false,
      ),
    ])
      ..addColumns([spent])
      ..where(b.month.equals(month))
      ..groupBy([b.id]);
    return q.watch().map((rows) {
      final now = today();
      final list = rows
          .map((r) => BudgetUsage(
                budget: r.readTable(b),
                category: r.readTable(c),
                spent: r.read(spent) ?? 0,
                today: now,
              ))
          .toList()
        ..sort((x, y) {
          final s = y.status.index.compareTo(x.status.index);
          return s != 0 ? s : y.percent.compareTo(x.percent);
        });
      return list;
    });
  }

  /// Budget dengan status terburuk (untuk kartu peringatan Beranda), atau
  /// null jika semua aman / belum ada budget.
  Stream<BudgetUsage?> watchWorstBudget(
    String month, {
    DateTime Function() today = DateTime.now,
  }) =>
      watchBudgets(month, today: today).map((list) =>
          list.isEmpty || list.first.status == BudgetStatus.aman
              ? null
              : list.first);

  /// Atur limit kategori di bulan [month] (buat baru atau timpa).
  Future<void> setLimit({
    required int categoryId,
    required String month,
    required int limitAmount,
  }) async {
    parseMonthKey(month); // validasi format
    if (limitAmount <= 0) {
      throw const InvalidInputException('Limit budget harus lebih dari nol.');
    }
    await _db.into(_db.budgets).insert(
          BudgetsCompanion.insert(
              categoryId: categoryId, month: month, limitAmount: limitAmount),
          onConflict: DoUpdate(
            (_) => BudgetsCompanion(limitAmount: Value(limitAmount)),
            target: [_db.budgets.categoryId, _db.budgets.month],
          ),
        );
  }

  Future<void> delete(int budgetId) =>
      (_db.delete(_db.budgets)..where((b) => b.id.equals(budgetId))).go();

  /// "Salin dari bulan lalu": salin limit bulan sebelum [month] ke [month].
  /// Budget yang sudah ada di [month] tidak ditimpa. Mengembalikan jumlah
  /// budget yang disalin.
  Future<int> copyFromPreviousMonth(String month) => _db.transaction(() async {
        final m = parseMonthKey(month);
        final prev = monthKey(DateTime(m.year, m.month - 1));
        final source = await (_db.select(_db.budgets)
              ..where((b) => b.month.equals(prev)))
            .get();
        final existing = (await (_db.select(_db.budgets)
                  ..where((b) => b.month.equals(month)))
                .get())
            .map((b) => b.categoryId)
            .toSet();
        final toCopy =
            source.where((b) => !existing.contains(b.categoryId)).toList();
        await _db.batch((batch) => batch.insertAll(
              _db.budgets,
              toCopy.map((b) => BudgetsCompanion.insert(
                  categoryId: b.categoryId,
                  month: month,
                  limitAmount: b.limitAmount)),
            ));
        return toCopy.length;
      });
}
