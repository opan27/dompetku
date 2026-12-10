import 'package:drift/drift.dart';

import '../budget_period.dart';
import '../business_rules.dart';
import '../database.dart';
import '../models.dart';

/// Budget per kategori per bulan kunci (`yyyy-MM`) beserta total terpakai.
///
/// API `...Period...` memakai periode budget (PRD §5): limit dibaca dari
/// bulan kunci periode, terpakai dihitung di rentang periode, sisa per hari
/// terhadap sisa hari periode. API lama berbasis bulan kalender tetap ada
/// (setara mode tanggal tetap 1).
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
    return _watchBudgets(month, range.start, range.end, null, today);
  }

  /// Budget periode [period] (limit bulan kuncinya) + terpakai di rentang
  /// periode. Urut sama dengan [watchBudgets].
  Stream<List<BudgetUsage>> watchPeriodBudgets(
    BudgetPeriod period, {
    DateTime Function() today = DateTime.now,
  }) =>
      _watchBudgets(period.monthKey, period.start, period.endExclusive, period, today);

  Stream<List<BudgetUsage>> _watchBudgets(
    String month,
    DateTime start,
    DateTime end,
    BudgetPeriod? period,
    DateTime Function() today,
  ) {
    final range = (start: start, end: end);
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
                period: period,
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
      watchBudgets(month, today: today).map(_worst);

  /// [watchWorstBudget] untuk periode [period].
  Stream<BudgetUsage?> watchPeriodWorstBudget(
    BudgetPeriod period, {
    DateTime Function() today = DateTime.now,
  }) =>
      watchPeriodBudgets(period, today: today).map(_worst);

  static BudgetUsage? _worst(List<BudgetUsage> list) =>
      list.isEmpty || list.first.status == BudgetStatus.aman ? null : list.first;

  /// Ringkasan layar Budget bulan [month] (`yyyy-MM`): kategori pengeluaran
  /// yang punya budget + yang belum, total, dan jumlah budget bulan lalu
  /// yang bisa disalin. Satu query; ikut berubah saat budget, kategori,
  /// atau transaksi berubah. [today] dibaca ulang tiap emit.
  Stream<BudgetOverview> watchOverview(
    String month, {
    DateTime Function() today = DateTime.now,
  }) {
    final range = monthRange(parseMonthKey(month));
    return _watchOverview(month, range.start, range.end, null, today);
  }

  /// Ringkasan layar Budget untuk periode [period]: limit dari bulan
  /// kuncinya, terpakai di rentang periode, "bisa disalin" dari periode
  /// sebelumnya (= bulan kunci sebelumnya).
  Stream<BudgetOverview> watchPeriodOverview(
    BudgetPeriod period, {
    DateTime Function() today = DateTime.now,
  }) =>
      _watchOverview(period.monthKey, period.start, period.endExclusive, period, today);

  Stream<BudgetOverview> _watchOverview(
    String month,
    DateTime start,
    DateTime end,
    BudgetPeriod? period,
    DateTime Function() today,
  ) {
    final m = parseMonthKey(month);
    final range = (start: start, end: end);
    final prev = monthKey(DateTime(m.year, m.month - 1));
    final expense = TxType.expense.index;
    return _db
        .customSelect(
          '''
      SELECT c.*,
        b.id AS b_id, b.limit_amount AS b_limit,
        COALESCE((SELECT SUM(t.amount) FROM transactions t
          WHERE t.category_id = c.id AND t.type = $expense
            AND t.date >= ? AND t.date < ?), 0) AS spent,
        EXISTS(SELECT 1 FROM budgets pb
          WHERE pb.category_id = c.id AND pb.month = ?) AS in_prev
      FROM categories c
      LEFT JOIN budgets b ON b.category_id = c.id AND b.month = ?
      WHERE c.type = $expense
      ORDER BY c.sort_order, c.id
      ''',
          variables: [
            Variable.withDateTime(range.start),
            Variable.withDateTime(range.end),
            Variable.withString(prev),
            Variable.withString(month),
          ],
          readsFrom: {_db.categories, _db.budgets, _db.transactions},
        )
        .watch()
        .map((rows) {
          final now = today();
          final items = <BudgetUsage>[];
          final unbudgeted = <CategoryTotal>[];
          var copyable = 0;
          for (final r in rows) {
            final category = _db.categories.map(r.data);
            final spent = r.read<int>('spent');
            final budgetId = r.readNullable<int>('b_id');
            if (budgetId == null) {
              unbudgeted.add(CategoryTotal(category, spent));
              if (r.read<bool>('in_prev')) copyable++;
            } else {
              items.add(BudgetUsage(
                budget: Budget(
                  id: budgetId,
                  categoryId: category.id,
                  month: month,
                  limitAmount: r.read<int>('b_limit'),
                ),
                category: category,
                spent: spent,
                today: now,
                period: period,
              ));
            }
          }
          return BudgetOverview(
            month: month,
            today: now,
            items: items,
            unbudgeted: unbudgeted,
            copyableFromPrevious: copyable,
            period: period,
          );
        });
  }

  /// Atur limit kategori pengeluaran di bulan [month] (buat baru atau
  /// timpa). Lempar [InvalidInputException] (pesan siap tampil) jika limit
  /// ≤ 0, bulan tidak valid, kategori tidak ada, atau bukan pengeluaran.
  Future<void> setLimit({
    required int categoryId,
    required String month,
    required int limitAmount,
  }) =>
      _db.transaction(() async {
        _checkMonth(month);
        if (limitAmount <= 0) {
          throw const InvalidInputException('Limit budget-nya masih nol, isi dulu ya.');
        }
        final cat = await (_db.select(_db.categories)..where((c) => c.id.equals(categoryId))).getSingleOrNull();
        if (cat == null) {
          throw const InvalidInputException('Kategorinya sudah nggak ada, pilih yang lain ya.');
        }
        if (cat.type != TxType.expense) {
          throw InvalidInputException('"${cat.name}" itu kategori pemasukan, '
              'budget cuma buat kategori pengeluaran ya.');
        }
        await _db.into(_db.budgets).insert(
              BudgetsCompanion.insert(categoryId: categoryId, month: month, limitAmount: limitAmount),
              onConflict: DoUpdate(
                (_) => BudgetsCompanion(limitAmount: Value(limitAmount)),
                target: [_db.budgets.categoryId, _db.budgets.month],
              ),
            );
      });

  Future<void> delete(int budgetId) => (_db.delete(_db.budgets)..where((b) => b.id.equals(budgetId))).go();

  /// Hapus limit kategori [categoryId] di bulan [month] (tidak apa-apa jika
  /// memang belum ada).
  Future<void> deleteLimit({required int categoryId, required String month}) =>
      (_db.delete(_db.budgets)..where((b) => b.categoryId.equals(categoryId) & b.month.equals(month))).go();

  /// "Salin dari bulan lalu": salin limit bulan sebelum [month] ke [month].
  /// Budget yang sudah ada di [month] tidak ditimpa, kategori yang kini
  /// bukan pengeluaran dilewati. Bulan lalu kosong → 0, tidak ada yang
  /// berubah. Mengembalikan jumlah budget yang disalin. Atomik.
  Future<int> copyFromPreviousMonth(String month) => _db.transaction(() async {
        final m = _checkMonth(month);
        final prev = monthKey(DateTime(m.year, m.month - 1));
        final b = _db.budgets;
        final c = _db.categories;
        final source = await (_db.select(b).join([
          innerJoin(c, c.id.equalsExp(b.categoryId)),
        ])
              ..where(b.month.equals(prev) & c.type.equalsValue(TxType.expense)))
            .map((r) => r.readTable(b))
            .get();
        final existing =
            (await (_db.select(b)..where((x) => x.month.equals(month))).get()).map((x) => x.categoryId).toSet();
        final toCopy = source.where((x) => !existing.contains(x.categoryId)).toList();
        if (toCopy.isEmpty) return 0;
        await _db.batch((batch) => batch.insertAll(
              b,
              toCopy.map(
                  (x) => BudgetsCompanion.insert(categoryId: x.categoryId, month: month, limitAmount: x.limitAmount)),
            ));
        return toCopy.length;
      });

  /// "Salin dari bulan lalu" untuk periode [period]: salin limit periode
  /// sebelumnya (bulan kunci sebelumnya) ke bulan kunci [period].
  Future<int> copyFromPreviousPeriod(BudgetPeriod period) => copyFromPreviousMonth(period.monthKey);

  /// Validasi kunci bulan `yyyy-MM`; pesan ramah jika salah format.
  DateTime _checkMonth(String month) {
    final ok = RegExp(r'^\d{4}-\d{2}$').hasMatch(month);
    final mm = ok ? int.parse(month.substring(5)) : 0;
    if (!ok || mm < 1 || mm > 12) {
      throw const InvalidInputException('Bulannya nggak valid, coba lagi ya.');
    }
    return parseMonthKey(month);
  }
}
