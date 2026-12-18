import 'package:drift/drift.dart';

import '../../core/utils/format.dart';
import '../database.dart';
import '../models.dart';

/// Utang & piutang + riwayat cicilan (`debt_payments`).
///
/// Kolom `debts.paid` adalah total cicilan yang dijaga sinkron setiap kali
/// cicilan ditambah/dihapus (dalam satu transaksi DB).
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

  Future<int> add({
    required String person,
    required DebtDirection direction,
    required int amount,
    String note = '',
    DateTime? dueDate,
  }) async {
    _check(person, amount);
    return _db.into(_db.debts).insert(DebtsCompanion.insert(
          person: person.trim(),
          direction: direction,
          amount: amount,
          note: Value(note.trim()),
          dueDate: Value(dueDate),
        ));
  }

  /// Ubah data utang. `paid` tidak diubah lewat sini. Lempar
  /// [ReceiptLinkedException] jika piutang berasal dari struk.
  Future<void> update({
    required int id,
    required String person,
    required DebtDirection direction,
    required int amount,
    String note = '',
    DateTime? dueDate,
  }) async {
    _check(person, amount);
    final current = await _get(id);
    if (current != null) _guardReceipt(current);
    if (current != null && amount < current.paid) {
      throw InvalidInputException(
          'Nominal nggak boleh di bawah yang udah dibayar (${rupiah(current.paid)}).');
    }
    await (_db.update(_db.debts)..where((d) => d.id.equals(id))).write(
        DebtsCompanion(
            person: Value(person.trim()),
            direction: Value(direction),
            amount: Value(amount),
            note: Value(note.trim()),
            dueDate: Value(dueDate)));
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

  /// Catat cicilan. Tidak boleh melebihi sisa. Mengembalikan id cicilan.
  Future<int> addPayment(int debtId, int amount, {DateTime? date}) async {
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
      final id = await _db.into(_db.debtPayments).insert(
          DebtPaymentsCompanion.insert(
              debtId: debtId, amount: amount, date: date ?? DateTime.now()));
      await _addPaid(debtId, amount);
      return id;
    });
  }

  /// Tandai lunas: catat cicilan sebesar sisa. Mengembalikan id cicilan,
  /// atau null jika sudah lunas.
  Future<int?> markPaid(int debtId, {DateTime? date}) =>
      _db.transaction(() async {
        final debt = await _get(debtId);
        if (debt == null) return null;
        final remaining = DebtView(debt).remaining;
        if (remaining <= 0) return null;
        return addPayment(debtId, remaining, date: date);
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
