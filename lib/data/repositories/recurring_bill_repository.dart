import 'package:drift/drift.dart';

import '../business_rules.dart';
import '../database.dart';
import '../models.dart';
import 'wallet_repository.dart';

/// Tagihan rutin bulanan (kos, langganan, dll) + daftar item jatuh tempo
/// untuk pengingat (tagihan, utang/piutang, paylater berutang).
class RecurringBillRepository {
  RecurringBillRepository(this._db);
  final AppDatabase _db;

  // ─── Tagihan rutin ─────────────────────────────────────────────────────

  /// Semua tagihan (aktif dulu), urut tanggal jatuh tempo lalu id.
  Stream<List<RecurringBillView>> watchBills() => _billsQuery().watch().map(_mapBills);

  /// Satu tagihan; null jika sudah dihapus.
  Stream<RecurringBillView?> watchBill(int id) =>
      (_billsQuery()..where(_db.recurringBills.id.equals(id))).watch().map((rows) {
        final list = _mapBills(rows);
        return list.isEmpty ? null : list.first;
      });

  Future<RecurringBill?> getById(int id) =>
      (_db.select(_db.recurringBills)..where((b) => b.id.equals(id))).getSingleOrNull();

  JoinedSelectStatement<HasResultSet, dynamic> _billsQuery() {
    final b = _db.recurringBills;
    return _db.select(b).join([
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(b.categoryId)),
      innerJoin(_db.wallets, _db.wallets.id.equalsExp(b.walletId)),
    ])
      ..orderBy([
        OrderingTerm.desc(b.active),
        OrderingTerm.asc(b.dayOfMonth),
        OrderingTerm.asc(b.id),
      ]);
  }

  List<RecurringBillView> _mapBills(List<TypedResult> rows) => rows
      .map((r) => RecurringBillView(
            r.readTable(_db.recurringBills),
            r.readTableOrNull(_db.categories),
            r.readTable(_db.wallets),
          ))
      .toList();

  /// Tambah tagihan. Lempar [InvalidInputException] jika data tidak valid.
  Future<int> add({
    required String name,
    required int amount,
    required int walletId,
    required int dayOfMonth,
    int? categoryId,
    bool active = true,
  }) =>
      _db.transaction(() async {
        final trimmed = await _validate(
            name: name, amount: amount, walletId: walletId, dayOfMonth: dayOfMonth, categoryId: categoryId);
        return _db.into(_db.recurringBills).insert(RecurringBillsCompanion.insert(
              name: trimmed,
              amount: amount,
              walletId: walletId,
              dayOfMonth: dayOfMonth,
              categoryId: Value(categoryId),
              active: Value(active),
            ));
      });

  /// Simpan hasil edit (seluruh baris).
  Future<void> update(RecurringBill bill) => _db.transaction(() async {
        final old = await getById(bill.id);
        if (old == null) {
          throw const InvalidInputException('Tagihannya sudah nggak ada.');
        }
        final trimmed = await _validate(
          name: bill.name,
          amount: bill.amount,
          walletId: bill.walletId,
          dayOfMonth: bill.dayOfMonth,
          categoryId: bill.categoryId,
          // Dompet lama boleh tetap dipakai walau sudah diarsipkan.
          archivedOk: old.walletId,
        );
        await _db.update(_db.recurringBills).replace(bill.copyWith(name: trimmed));
      });

  Future<void> setActive(int id, bool active) => (_db.update(_db.recurringBills)..where((b) => b.id.equals(id)))
      .write(RecurringBillsCompanion(active: Value(active)));

  Future<void> delete(int id) => (_db.delete(_db.recurringBills)..where((b) => b.id.equals(id))).go();

  /// Validasi & kembalikan nama yang sudah di-trim.
  Future<String> _validate({
    required String name,
    required int amount,
    required int walletId,
    required int dayOfMonth,
    int? categoryId,
    int? archivedOk,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidInputException('Nama tagihannya belum diisi.');
    }
    if (trimmed.length > 40) {
      throw const InvalidInputException('Nama tagihannya kepanjangan, maksimal 40 huruf ya.');
    }
    if (amount <= 0) {
      throw const InvalidInputException('Nominal tagihannya masih nol, isi dulu ya.');
    }
    if (dayOfMonth < 1 || dayOfMonth > 31) {
      throw const InvalidInputException('Tanggal tagihannya pilih antara 1 sampai 31 ya.');
    }
    final wallet = await (_db.select(_db.wallets)..where((w) => w.id.equals(walletId))).getSingleOrNull();
    if (wallet == null) {
      throw const InvalidInputException('Dompetnya nggak ketemu, pilih yang lain ya.');
    }
    if (wallet.archived && wallet.id != archivedOk) {
      throw InvalidInputException('Dompet "${wallet.name}" sudah diarsipkan, pilih dompet lain ya.');
    }
    if (categoryId != null) {
      final cat = await (_db.select(_db.categories)..where((c) => c.id.equals(categoryId))).getSingleOrNull();
      if (cat == null) {
        throw const InvalidInputException('Kategorinya sudah nggak ada, pilih yang lain ya.');
      }
      if (cat.type != TxType.expense) {
        throw InvalidInputException('"${cat.name}" itu kategori pemasukan, pilih kategori pengeluaran ya.');
      }
    }
    return trimmed;
  }

  // ─── Item jatuh tempo (pengingat H-3 & hari H) ─────────────────────────

  /// Item jatuh tempo, realtime (ikut perubahan tagihan, utang, dompet,
  /// transaksi) relatif terhadap [today].
  Stream<List<DueSource>> watchDueItems(DateTime today) => _db
      .customSelect('SELECT 1', readsFrom: {
        _db.recurringBills,
        _db.debts,
        _db.wallets,
        _db.transactions,
      })
      .watch()
      .asyncMap((_) => getDueItems(today))
      .distinct(_sameList);

  /// Item jatuh tempo, urut tanggal lalu kunci:
  /// - tagihan aktif → jatuh tempo berikutnya ≥ [today] (tanggal di-clamp ke
  ///   panjang bulan);
  /// - utang/piutang belum lunas yang punya tanggal jatuh tempo (tanggal
  ///   apa adanya, bisa sudah lewat); nominal = sisa;
  /// - dompet paylater aktif yang berutang & punya `dueDay` → jatuh tempo
  ///   berikutnya ≥ [today]; nominal = utang.
  Future<List<DueSource>> getDueItems(DateTime today) async {
    final items = <DueSource>[];

    final bills = await (_db.select(_db.recurringBills)..where((b) => b.active.equals(true))).get();
    for (final b in bills) {
      items.add(DueSource(
        key: 'bill:${b.id}',
        title: b.name,
        amount: b.amount,
        dueDate: monthlyDueOnOrAfter(b.dayOfMonth, today),
        kind: DueKind.bill,
      ));
    }

    final debts = await (_db.select(_db.debts)
          ..where((d) => d.dueDate.isNotNull() & d.paid.isSmallerThan(d.amount)))
        .get();
    for (final d in debts) {
      final due = d.dueDate!.toLocal();
      final iOwe = d.direction == DebtDirection.iOwe;
      items.add(DueSource(
        key: 'debt:${d.id}',
        title: iOwe ? 'Bayar utang ke ${d.person}' : 'Tagih ${d.person}',
        amount: DebtView(d).remaining,
        dueDate: DateTime(due.year, due.month, due.day),
        kind: DueKind.debt,
      ));
    }

    final wallets = await WalletRepository(_db).watchWallets().first;
    for (final w in wallets) {
      final day = w.wallet.dueDay;
      if (!w.isPaylater || w.debt <= 0 || day == null) continue;
      items.add(DueSource(
        key: 'paylater:${w.id}',
        title: 'Bayar tagihan ${w.name}',
        amount: w.debt,
        dueDate: monthlyDueOnOrAfter(day, today),
        kind: DueKind.paylater,
      ));
    }

    items.sort((a, b) {
      final c = a.dueDate.compareTo(b.dueDate);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
    return items;
  }

  static bool _sameList(List<DueSource> a, List<DueSource> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
