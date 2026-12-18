import 'package:drift/drift.dart';

import '../database.dart';
import '../models.dart';

/// Dompet: daftar + saldo, tambah/edit, arsip, hapus (hanya jika kosong).
class WalletRepository {
  WalletRepository(this._db);
  final AppDatabase _db;

  /// Dompet beserta saldo, urut id.
  /// Saldo = initialBalance + Σ income − Σ expense − Σ transfer keluar
  /// + Σ transfer masuk (PRD §5) + mutasi utang/piutang ber-dompet (v6):
  /// − piutang dibuat + cicilan piutang diterima + utang dibuat − cicilan
  /// utang dibayar. Mutasi utang bukan pemasukan/pengeluaran (tidak masuk
  /// statistik/budget), hanya saldo.
  ///
  /// Satu-satunya rumus saldo di aplikasi: total saldo, utang paylater,
  /// uang bebas & sisa limit semua turunan dari sini.
  Stream<List<WalletWithBalance>> watchWallets({bool includeArchived = false}) {
    final where = includeArchived ? '' : 'WHERE w.archived = 0';
    final income = TxType.income.index;
    final outgoing = '${TxType.expense.index}, ${TxType.transfer.index}';
    final transfer = TxType.transfer.index;
    final theyOweMe = DebtDirection.theyOweMe.index;
    final iOwe = DebtDirection.iOwe.index;
    return _db
        .customSelect(
          '''
      SELECT w.*,
        w.initial_balance
        + COALESCE((SELECT SUM(amount) FROM transactions t
            WHERE t.wallet_id = w.id AND t.type = $income), 0)
        - COALESCE((SELECT SUM(amount) FROM transactions t
            WHERE t.wallet_id = w.id AND t.type IN ($outgoing)), 0)
        + COALESCE((SELECT SUM(amount) FROM transactions t
            WHERE t.to_wallet_id = w.id AND t.type = $transfer), 0)
        + COALESCE((SELECT SUM(CASE d.direction
              WHEN $iOwe THEN d.amount WHEN $theyOweMe THEN -d.amount END)
            FROM debts d WHERE d.wallet_id = w.id), 0)
        + COALESCE((SELECT SUM(CASE d.direction
              WHEN $theyOweMe THEN p.amount WHEN $iOwe THEN -p.amount END)
            FROM debt_payments p JOIN debts d ON d.id = p.debt_id
            WHERE p.wallet_id = w.id), 0)
        AS balance
      FROM wallets w $where ORDER BY w.id
      ''',
          readsFrom: {
            _db.wallets,
            _db.transactions,
            _db.debts,
            _db.debtPayments,
          },
        )
        .watch()
        .map((rows) => rows
            .map((r) => WalletWithBalance(
                  _db.wallets.map(r.data),
                  r.read<int>('balance'),
                ))
            .toList());
  }

  /// Satu dompet + saldo (termasuk yang diarsipkan); null jika tidak ada.
  Stream<WalletWithBalance?> watchWallet(int id) =>
      watchWallets(includeArchived: true).map((list) {
        for (final w in list) {
          if (w.id == id) return w;
        }
        return null;
      });

  /// Total saldo = Σ saldo dompet **non-paylater** yang tidak diarsipkan
  /// (PRD §5). Utang paylater ada di [watchBalanceSummary].
  Stream<int> watchTotalBalance() =>
      watchBalanceSummary().map((s) => s.saldo).distinct();

  /// Saldo, utang paylater, uang bebas, sisa limit (Beranda, PRD §6.3).
  Stream<BalanceSummary> watchBalanceSummary() =>
      watchWallets().map(BalanceSummary.fromWallets).distinct();

  Future<Wallet?> getById(int id) =>
      (_db.select(_db.wallets)..where((w) => w.id.equals(id)))
          .getSingleOrNull();

  Future<int> add({
    required String name,
    required WalletKind kind,
    int initialBalance = 0,
    String? color,
    int? creditLimit,
    int? dueDay,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidInputException('Nama dompet belum diisi.');
    }
    final p = paylaterFields(kind, creditLimit: creditLimit, dueDay: dueDay);
    return _db.into(_db.wallets).insert(WalletsCompanion.insert(
          name: trimmed,
          kind: kind,
          initialBalance: Value(initialBalance),
          color: color == null ? const Value.absent() : Value(color),
          creditLimit: Value(p.creditLimit),
          dueDay: Value(p.dueDay),
        ));
  }

  /// Simpan perubahan nama/jenis/saldo awal/warna/arsip, plus limit kredit
  /// & jatuh tempo (`wallet.creditLimit`/`wallet.dueDay`, khusus paylater;
  /// untuk jenis lain otomatis dikosongkan).
  Future<void> update(Wallet wallet) async {
    if (wallet.name.trim().isEmpty) {
      throw const InvalidInputException('Nama dompet belum diisi.');
    }
    final p = paylaterFields(wallet.kind,
        creditLimit: wallet.creditLimit, dueDay: wallet.dueDay);
    await _db.update(_db.wallets).replace(wallet.copyWith(
          name: wallet.name.trim(),
          creditLimit: Value(p.creditLimit),
          dueDay: Value(p.dueDay),
        ));
  }

  /// Validasi kolom khusus paylater: limit > 0, jatuh tempo 1–28. Jenis
  /// selain paylater selalu disimpan null (nilai yang dikirim diabaikan).
  static ({int? creditLimit, int? dueDay}) paylaterFields(
    WalletKind kind, {
    int? creditLimit,
    int? dueDay,
  }) {
    if (kind != WalletKind.paylater) return (creditLimit: null, dueDay: null);
    if (creditLimit != null && creditLimit <= 0) {
      throw const InvalidInputException(
          'Limit kreditnya harus lebih dari nol, atau kosongkan aja.');
    }
    if (dueDay != null && (dueDay < 1 || dueDay > 28)) {
      throw const InvalidInputException(
          'Tanggal jatuh temponya pilih antara 1 sampai 28 ya.');
    }
    return (creditLimit: creditLimit, dueDay: dueDay);
  }

  Future<void> setArchived(int id, bool archived) =>
      (_db.update(_db.wallets)..where((w) => w.id.equals(id)))
          .write(WalletsCompanion(archived: Value(archived)));

  /// True jika dompet dipakai transaksi (asal/tujuan), tagihan rutin,
  /// struk, utang/piutang, atau cicilan utang.
  Future<bool> isInUse(int id) async {
    final tx = await (_db.selectOnly(_db.transactions)
          ..addColumns([_db.transactions.id])
          ..where(_db.transactions.walletId.equals(id) |
              _db.transactions.toWalletId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    if (tx != null) return true;
    final bill = await (_db.selectOnly(_db.recurringBills)
          ..addColumns([_db.recurringBills.id])
          ..where(_db.recurringBills.walletId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    if (bill != null) return true;
    // Struk (v5) bisa tanpa transaksi bila semua item jadi piutang.
    final receipt = await (_db.selectOnly(_db.receipts)
          ..addColumns([_db.receipts.id])
          ..where(_db.receipts.walletId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    if (receipt != null) return true;
    // Utang/piutang & cicilan ber-dompet (v6) ikut membentuk saldo.
    final debt = await (_db.selectOnly(_db.debts)
          ..addColumns([_db.debts.id])
          ..where(_db.debts.walletId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    if (debt != null) return true;
    final payment = await (_db.selectOnly(_db.debtPayments)
          ..addColumns([_db.debtPayments.id])
          ..where(_db.debtPayments.walletId.equals(id))
          ..limit(1))
        .getSingleOrNull();
    return payment != null;
  }

  /// Hapus permanen. Lempar [WalletInUseException] jika dompet masih
  /// dipakai — gunakan [setArchived] sebagai gantinya.
  Future<void> delete(int id) => _db.transaction(() async {
        if (await isInUse(id)) throw const WalletInUseException();
        await (_db.delete(_db.wallets)..where((w) => w.id.equals(id))).go();
      });
}
