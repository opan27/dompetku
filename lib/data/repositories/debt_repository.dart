import 'package:drift/drift.dart';

import '../../core/utils/format.dart';
import '../database.dart';
import '../models.dart';

/// Utang & piutang + riwayat cicilan (`debt_payments`).
///
/// Kolom `debts.paid` adalah total cicilan yang dijaga sinkron setiap kali
/// cicilan ditambah/dihapus (dalam satu transaksi DB).
///
/// Sejak v6 utang & cicilan bisa memakai dompet (`wallet_id`). Saldo tidak
/// disimpan, melainkan dihitung di `WalletRepository.watchWallets`, jadi
/// hapus/urungkan otomatis memulihkan saldo. Mutasi ini bukan
/// pemasukan/pengeluaran (lihat [watchMovements]).
class DebtRepository {
  DebtRepository(this._db);
  final AppDatabase _db;

  /// Daftar utang/piutang. [direction] null = semua. Belum lunas dulu,
  /// lalu jatuh tempo terdekat.
  Stream<List<DebtView>> watchDebts({DebtDirection? direction}) {
    final q = _db.select(_db.debts)
      ..orderBy([
        (d) => OrderingTerm.asc(d.paid.isBiggerOrEqual(d.amount)),
        (d) => OrderingTerm(expression: d.dueDate, nulls: NullsOrder.last),
        (d) => OrderingTerm.asc(d.id),
      ]);
    if (direction != null) q.where((d) => d.direction.equalsValue(direction));
    return q.watch().map((rows) => rows.map(DebtView.new).toList());
  }

  Stream<DebtView?> watchDebt(int id) =>
      (_db.select(_db.debts)..where((d) => d.id.equals(id)))
          .watchSingleOrNull()
          .map((d) => d == null ? null : DebtView(d));

  /// Total sisa yang belum lunas per arah.
  Stream<DebtSummary> watchSummary() => watchDebts().map((list) {
        var theyOweMe = 0;
        var iOwe = 0;
        for (final d in list) {
          if (d.debt.direction == DebtDirection.theyOweMe) {
            theyOweMe += d.remaining;
          } else {
            iOwe += d.remaining;
          }
        }
        return DebtSummary(theyOweMe: theyOweMe, iOwe: iOwe);
      });

  /// Riwayat cicilan satu utang, terbaru dulu.
  Stream<List<DebtPayment>> watchPayments(int debtId) =>
      (_db.select(_db.debtPayments)
            ..where((p) => p.debtId.equals(debtId))
            ..orderBy([
              (p) => OrderingTerm.desc(p.date),
              (p) => OrderingTerm.desc(p.id),
            ]))
          .watch();

  /// Catat utang/piutang. [walletId] terisi = saldo dompet ikut berubah
  /// (piutang: berkurang, utang: bertambah); null = tidak dari dompet.
  /// [createdAt] = tanggal mutasi di Riwayat (default sekarang).
  Future<int> add({
    required String person,
    required DebtDirection direction,
    required int amount,
    String note = '',
    DateTime? dueDate,
    int? walletId,
    DateTime? createdAt,
  }) async {
    _check(person, amount);
    return _db.transaction(() async {
      await _checkWallet(walletId);
      return _db.into(_db.debts).insert(DebtsCompanion.insert(
            person: person.trim(),
            direction: direction,
            amount: amount,
            note: Value(note.trim()),
            dueDate: Value(dueDate),
            walletId: Value(walletId),
            createdAt: Value(createdAt ?? DateTime.now()),
          ));
    });
  }

  /// Ubah data utang. `paid` tidak diubah lewat sini. [walletId] absen =
  /// dompet tetap; `Value(null)` = lepas dari dompet. [direction] ditolak
  /// berubah kalau [DebtView.directionLocked]. Lempar
  /// [ReceiptLinkedException] jika piutang berasal dari struk.
  Future<void> update({
    required int id,
    required String person,
    required DebtDirection direction,
    required int amount,
    String note = '',
    DateTime? dueDate,
    Value<int?> walletId = const Value.absent(),
  }) async {
    _check(person, amount);
    await _db.transaction(() async {
      final current = await _get(id);
      if (current != null) _guardReceipt(current);
      if (current != null &&
          direction != current.direction &&
          DebtView(current).directionLocked) {
        throw const InvalidInputException(
            'Arah utangnya udah nggak bisa diganti. Hapus lalu buat ulang kalau salah arah.');
      }
      if (current != null && amount < current.paid) {
        throw InvalidInputException(
            'Nominal nggak boleh di bawah yang udah dibayar (${rupiah(current.paid)}).');
      }
      if (walletId.present) {
        await _checkWallet(walletId.value, keep: current?.walletId);
      }
      await (_db.update(_db.debts)..where((d) => d.id.equals(id))).write(
          DebtsCompanion(
              person: Value(person.trim()),
              direction: Value(direction),
              amount: Value(amount),
              note: Value(note.trim()),
              dueDate: Value(dueDate),
              walletId: walletId));
    });
  }

  /// Hapus utang (cicilan ikut terhapus lewat FK cascade). Lempar
  /// [ReceiptLinkedException] jika piutang berasal dari struk.
  Future<void> delete(int id) => _db.transaction(() async {
        final current = await _get(id);
        if (current == null) return;
        _guardReceipt(current);
        await (_db.delete(_db.debts)..where((d) => d.id.equals(id))).go();
      });

  /// Piutang dari struk hanya boleh diubah/dihapus lewat ReceiptRepository
  /// (cicilan tetap boleh lewat sini).
  static void _guardReceipt(Debt debt) {
    final receiptId = debt.receiptId;
    if (receiptId != null) throw ReceiptLinkedException.debt(receiptId);
  }

  /// Catat cicilan. Tidak boleh melebihi sisa. [walletId] terisi = saldo
  /// dompet ikut berubah (cicilan piutang: bertambah, cicilan utang:
  /// berkurang). Mengembalikan id cicilan.
  Future<int> addPayment(int debtId, int amount,
      {DateTime? date, int? walletId}) async {
    if (amount <= 0) {
      throw const InvalidInputException(
          'Nominal cicilan harus lebih dari nol.');
    }
    return _db.transaction(() async {
      final debt = await _get(debtId);
      if (debt == null) {
        throw const InvalidInputException('Catatan utangnya sudah nggak ada.');
      }
      if (amount > DebtView(debt).remaining) {
        throw const InvalidInputException('Cicilannya melebihi sisa utang.');
      }
      await _checkWallet(walletId);
      final id = await _db.into(_db.debtPayments).insert(
          DebtPaymentsCompanion.insert(
              debtId: debtId,
              amount: amount,
              date: date ?? DateTime.now(),
              walletId: Value(walletId)));
      await _addPaid(debtId, amount);
      return id;
    });
  }

  /// Tandai lunas: catat cicilan sebesar sisa. [walletId] absen = dompet
  /// utangnya (kalau masih aktif), selain itu tidak dari dompet.
  /// Mengembalikan id cicilan, atau null jika sudah lunas.
  Future<int?> markPaid(int debtId,
          {DateTime? date, Value<int?> walletId = const Value.absent()}) =>
      _db.transaction(() async {
        final debt = await _get(debtId);
        if (debt == null) return null;
        final remaining = DebtView(debt).remaining;
        if (remaining <= 0) return null;
        final wallet =
            walletId.present ? walletId.value : await _activeWallet(debt.walletId);
        return addPayment(debtId, remaining, date: date, walletId: wallet);
      });

  /// Pulihkan cicilan yang barusan dihapus persis (id, tanggal, dompet sama),
  /// untuk "Urungkan". Dompet yang sudah diarsipkan tetap boleh.
  Future<void> restorePayment(DebtPayment p) => _db.transaction(() async {
        final debt = await _get(p.debtId);
        if (debt == null) {
          throw const InvalidInputException('Catatan utangnya sudah nggak ada.');
        }
        if (p.amount > DebtView(debt).remaining) {
          throw const InvalidInputException('Cicilannya melebihi sisa utang.');
        }
        await _db.into(_db.debtPayments).insert(p);
        await _addPaid(p.debtId, p.amount);
      });

  /// Hapus satu cicilan dan kurangi `paid` (minimum 0).
  Future<void> deletePayment(int paymentId) => _db.transaction(() async {
        final p = await (_db.select(_db.debtPayments)
              ..where((x) => x.id.equals(paymentId)))
            .getSingleOrNull();
        if (p == null) return;
        await (_db.delete(_db.debtPayments)
              ..where((x) => x.id.equals(paymentId)))
            .go();
        await _addPaid(p.debtId, -p.amount);
      });

  /// Mutasi saldo dari utang/piutang & cicilan yang memakai dompet, terbaru
  /// dulu (tanggal sama: cicilan dulu, lalu id terbesar). Bukan transaksi:
  /// hanya untuk baris netral Riwayat.
  Stream<List<DebtMovementView>> watchMovements(
      [DebtMovementFilter filter = const DebtMovementFilter()]) {
    return _db
        .customSelect('SELECT 1',
            readsFrom: {_db.debts, _db.debtPayments, _db.wallets})
        .watch()
        .asyncMap((_) => getMovements(filter));
  }

  /// Versi sekali ambil dari [watchMovements].
  Future<List<DebtMovementView>> getMovements(
      [DebtMovementFilter filter = const DebtMovementFilter()]) async {
    final d = _db.debts;
    final w = _db.wallets;
    final debtRows = await (_db.select(d).join([
      innerJoin(w, w.id.equalsExp(d.walletId)),
    ])
          ..where(d.walletId.isNotNull()))
        .get();
    final p = _db.debtPayments;
    final payRows = await (_db.select(p).join([
      innerJoin(d, d.id.equalsExp(p.debtId)),
      innerJoin(w, w.id.equalsExp(p.walletId)),
    ])
          ..where(p.walletId.isNotNull()))
        .get();
    final out = <DebtMovementView>[
      for (final r in debtRows)
        _movement(r.readTable(d), r.readTable(w)),
      for (final r in payRows)
        _movement(r.readTable(d), r.readTable(w), payment: r.readTable(p)),
    ].where(filter.matches).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        if (byDate != 0) return byDate;
        final aPay = a.paymentId != null, bPay = b.paymentId != null;
        if (aPay != bPay) return aPay ? -1 : 1;
        return (b.paymentId ?? b.debtId).compareTo(a.paymentId ?? a.debtId);
      });
    return out;
  }

  static DebtMovementView _movement(Debt debt, Wallet wallet,
      {DebtPayment? payment}) {
    final theyOweMe = debt.direction == DebtDirection.theyOweMe;
    return DebtMovementView(
      kind: payment == null
          ? (theyOweMe ? DebtMovementKind.lent : DebtMovementKind.borrowed)
          : (theyOweMe ? DebtMovementKind.repaidToMe : DebtMovementKind.iRepaid),
      person: debt.person.trim(),
      amount: payment?.amount ?? debt.amount,
      wallet: wallet,
      date: payment?.date ?? debt.createdAt,
      debtId: debt.id,
      paymentId: payment?.id,
      receiptId: debt.receiptId,
      note: debt.note,
    );
  }

  /// Dompet [walletId] harus ada & aktif (kecuali sama dengan [keep], dompet
  /// lama yang sudah diarsipkan). null = tidak dari dompet, selalu boleh.
  Future<void> _checkWallet(int? walletId, {int? keep}) async {
    if (walletId == null) return;
    final wallet = await (_db.select(_db.wallets)
          ..where((w) => w.id.equals(walletId)))
        .getSingleOrNull();
    if (wallet == null) {
      throw const InvalidInputException(
          'Dompetnya nggak ketemu, pilih yang lain ya.');
    }
    if (wallet.archived && wallet.id != keep) {
      throw InvalidInputException(
          'Dompet "${wallet.name}" sudah diarsipkan, pilih dompet lain ya.');
    }
  }

  /// [walletId] kalau dompetnya masih ada & aktif, selain itu null.
  Future<int?> _activeWallet(int? walletId) async {
    if (walletId == null) return null;
    final wallet = await (_db.select(_db.wallets)
          ..where((w) => w.id.equals(walletId)))
        .getSingleOrNull();
    return wallet == null || wallet.archived ? null : wallet.id;
  }

  Future<Debt?> _get(int id) =>
      (_db.select(_db.debts)..where((d) => d.id.equals(id))).getSingleOrNull();

  Future<void> _addPaid(int debtId, int delta) => _db.customUpdate(
        'UPDATE debts SET paid = MAX(paid + ?, 0) WHERE id = ?',
        variables: [Variable.withInt(delta), Variable.withInt(debtId)],
        updates: {_db.debts},
      );

  void _check(String person, int amount) {
    if (person.trim().isEmpty) {
      throw const InvalidInputException('Nama orangnya belum diisi.');
    }
    if (amount <= 0) {
      throw const InvalidInputException('Nominal harus lebih dari nol.');
    }
  }
}
