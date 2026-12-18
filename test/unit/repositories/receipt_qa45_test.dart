// QA T-45 (data): pengaman transaksi/piutang struk (Q45-1), total aktual &
// outOfSync, suggestWallet dengan dompet default & lewati paylater (Q45-5),
// Ubah struk setelah nama piutang diganti di Utang (Q45-7).
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart';
import 'package:dompetku/data/repositories/debt_repository.dart';
import 'package:dompetku/data/repositories/goal_repository.dart';
import 'package:dompetku/data/repositories/receipt_repository.dart';
import 'package:dompetku/data/repositories/transaction_repository.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late ReceiptRepository repo;
  late TransactionRepository txs;
  late DebtRepository debts;
  final bought = DateTime(2026, 12, 17, 19, 30);

  setUp(() {
    db = newTestDb();
    repo = ReceiptRepository(db, clock: () => DateTime(2026, 12, 18));
    txs = TransactionRepository(db);
    debts = DebtRepository(db);
  });
  tearDown(() => db.close());

  ReceiptItemDraft item(String name, int price, {int? cat, String? person}) =>
      ReceiptItemDraft(
          name: name,
          unitPrice: price,
          lineTotal: price,
          categoryId: cat,
          personName: person);

  ReceiptDraft draft({List<ReceiptItemDraft>? items}) => ReceiptDraft(
        merchant: 'Indomaret',
        purchasedAt: bought,
        walletId: bcaId,
        items: items ??
            [
              item('Susu', 20000, cat: makanId),
              item('Ongkos', 10000, cat: transportId),
              item('Kopi', 15000, person: 'Andi'),
            ],
      );

  Future<List<Transaction>> receiptTxs(int id) => (db.select(db.transactions)
        ..where((t) => t.receiptId.equals(id))
        ..orderBy([(t) => OrderingTerm.asc(t.id)]))
      .get();

  Future<List<Debt>> receiptDebts(int id) => (db.select(db.debts)
        ..where((t) => t.receiptId.equals(id))
        ..orderBy([(t) => OrderingTerm.asc(t.id)]))
      .get();

  Matcher linked(int receiptId, String message) =>
      throwsA(isA<ReceiptLinkedException>()
          .having((e) => e.receiptId, 'receiptId', receiptId)
          .having((e) => e.message, 'message', message));

  group('Q45-1 pengaman transaksi struk', () {
    test('update & delete transaksi struk ditolak, data utuh', () async {
      final id = await repo.saveReceipt(draft());
      final tx = (await receiptTxs(id)).first;
      const msg =
          'Transaksi ini bagian dari struk. Ubah atau hapus lewat struknya ya.';

      await expectLater(txs.update(tx.copyWith(amount: 1)), linked(id, msg));
      await expectLater(txs.delete(tx.id), linked(id, msg));
      expect(await receiptTxs(id), hasLength(2));
      expect((await txs.getById(tx.id))!.amount, tx.amount);
    });

    test('ReceiptLinkedException adalah InvalidInputException', () {
      const e = ReceiptLinkedException.transaction(7);
      expect(e, isA<InvalidInputException>());
      expect(e.receiptId, 7);
    });

    test('transaksi biasa tetap bisa diubah/dihapus & tidak bisa ditautkan',
        () async {
      final rid = await repo.saveReceipt(draft());
      final id = await txs.add(
          type: TxType.expense, amount: 1000, walletId: cashId);
      final tx = (await txs.getById(id))!;
      // Tautan struk tidak bisa dipasang lewat update biasa.
      await txs.update(tx.copyWith(amount: 2000, receiptId: Value(rid)));
      final updated = (await txs.getById(id))!;
      expect((updated.amount, updated.receiptId), (2000, null));
      expect(await txs.delete(id), isNotNull);
      await txs.restore(updated);
      expect(await txs.getById(id), updated);
    });

    test('struk dihapus → transaksi lepas (receiptId null) bisa diubah lagi',
        () async {
      // Data lama: struk terhapus via FK set null.
      final id = await repo.saveReceipt(draft());
      final tx = (await receiptTxs(id)).first;
      await db.customStatement('PRAGMA foreign_keys = ON');
      await (db.delete(db.receipts)..where((r) => r.id.equals(id))).go();
      final loose = (await txs.getById(tx.id))!;
      expect(loose.receiptId, isNull);
      await txs.update(loose.copyWith(amount: 5));
      expect((await txs.getById(tx.id))!.amount, 5);
    });
  });

  group('Q45-1 pengaman piutang struk', () {
    test('update & delete piutang struk ditolak; cicilan tetap boleh',
        () async {
      final id = await repo.saveReceipt(draft());
      final debt = (await receiptDebts(id)).single;
      const msg = 'Piutang ini dari struk. Ubah atau hapus lewat struknya ya.';

      await expectLater(
          debts.update(
              id: debt.id,
              person: 'Budi',
              direction: debt.direction,
              amount: debt.amount),
          linked(id, msg));
      await expectLater(debts.delete(debt.id), linked(id, msg));

      final pay = await debts.addPayment(debt.id, 5000);
      await debts.deletePayment(pay);
      expect(await debts.markPaid(debt.id), isNotNull);
      final after = (await receiptDebts(id)).single;
      expect((after.person, after.amount, after.paid),
          ('Andi', debt.amount, debt.amount));
    });

    test('piutang biasa tetap bisa diubah/dihapus', () async {
      final id = await debts.add(
          person: 'Sari', direction: DebtDirection.theyOweMe, amount: 1000);
      await debts.update(
          id: id,
          person: 'Sari K',
          direction: DebtDirection.theyOweMe,
          amount: 2000);
      expect((await debts.watchDebt(id).first)!.debt.person, 'Sari K');
      await debts.delete(id);
      expect(await debts.watchDebt(id).first, isNull);
      await debts.delete(id); // sudah tidak ada → diam
    });
  });

  group('Q45-1 jalur internal tidak terhalang', () {
    test('replace, hapus & urungkan struk tetap jalan', () async {
      final id = await repo.saveReceipt(draft());
      await debts.addPayment((await receiptDebts(id)).single.id, 1000);

      final d = (await repo.loadDraft(id))!..merchant = 'Alfamart';
      d.items.first.lineTotal = 25000;
      await repo.saveReceipt(d, replaceReceiptId: id);
      expect((await receiptTxs(id)).map((t) => t.amount), [25000, 10000]);

      final snap = (await repo.deleteReceipt(id))!;
      expect(await receiptTxs(id), isEmpty);
      await repo.restoreReceipt(snap);
      expect(await receiptTxs(id), hasLength(2));
      expect(await receiptDebts(id), hasLength(1));
    });

    test('resetAllData mengosongkan transaksi & piutang struk', () async {
      await repo.saveReceipt(draft());
      await db.resetAllData();
      expect(await db.select(db.transactions).get(), isEmpty);
      expect(await db.select(db.debts).get(), isEmpty);
      expect(await db.select(db.receipts).get(), isEmpty);
    });

    test('hapus dompet yang dipakai struk tetap ditolak sebagai WalletInUse',
        () async {
      await repo.saveReceipt(draft());
      await expectLater(WalletRepository(db).delete(bcaId),
          throwsA(isA<WalletInUseException>()));
    });

    test('hapus setoran Celengan (TransactionRepository.delete) tetap jalan',
        () async {
      final goals = GoalRepository(db);
      final goalId = await goals.add(name: 'Liburan', target: 100000);
      final depId = await goals.addDeposit(goalId, 5000, fromWalletId: cashId);
      expect(await goals.deleteDeposit(depId), isTrue);
    });
  });

  group('ReceiptDetail total aktual', () {
    test('sinkron setelah simpan', () async {
      final id = await repo.saveReceipt(draft());
      final detail = (await repo.getReceiptDetail(id))!;
      expect(detail.actualTotal, 45000);
      expect(detail.totalRecorded, 45000);
      expect(detail.outOfSync, isFalse);
    });

    test('data lama yang diubah langsung → outOfSync', () async {
      final id = await repo.saveReceipt(draft());
      final tx = (await receiptTxs(id)).first;
      await (db.update(db.transactions)..where((t) => t.id.equals(tx.id)))
          .write(const TransactionsCompanion(amount: Value(1)));
      final detail = (await repo.getReceiptDetail(id))!;
      expect(detail.actualTotal, 45000 - tx.amount + 1);
      expect(detail.outOfSync, isTrue);
    });
  });

  group('Q45-5 suggestWallet', () {
    test('defaultWalletId dipakai bila metode tak cocok', () async {
      expect(await repo.suggestWallet('QRIS', defaultWalletId: gopayId),
          gopayId);
      expect(await repo.suggestWallet(null, defaultWalletId: bcaId), bcaId);
      // Nama cocok tetap menang atas default.
      expect(await repo.suggestWallet('DEBIT BCA', defaultWalletId: gopayId),
          bcaId);
    });

    test('default arsip diabaikan; fallback lewati paylater & arsip',
        () async {
      final wallets = WalletRepository(db);
      // Semua seed diarsipkan, sisakan paylater (id kecil tak ada) + bank.
      for (final id in [1, 2, 3, 4]) {
        await wallets.setArchived(id, true);
      }
      final paylater = await db.into(db.wallets).insert(
          WalletsCompanion.insert(name: 'Kredivo', kind: WalletKind.paylater));
      expect(await repo.suggestWallet('QRIS'), paylater); // cuma itu
      final bank = await db.into(db.wallets).insert(
          WalletsCompanion.insert(name: 'Jago', kind: WalletKind.bank));
      expect(await repo.suggestWallet('QRIS'), bank);
      expect(await repo.suggestWallet(null, defaultWalletId: cashId), bank);
      // Paylater tetap bisa dipilih lewat nama atau sebagai default.
      expect(await repo.suggestWallet('KREDIVO'), paylater);
      expect(await repo.suggestWallet(null, defaultWalletId: paylater),
          paylater);
    });
  });

  group('Q45-7 Ubah setelah nama piutang diganti', () {
    /// Ganti nama langsung di DB (data sebelum pengaman Q45-1).
    Future<void> rename(int debtId, String name) =>
        (db.update(db.debts)..where((d) => d.id.equals(debtId)))
            .write(DebtsCompanion(person: Value(name)));

    test('piutang dicicil + diganti nama → Ubah tetap jalan, nama dipertahankan',
        () async {
      final id = await repo.saveReceipt(draft());
      final debt = (await receiptDebts(id)).single;
      await debts.addPayment(debt.id, 5000);
      await rename(debt.id, 'Andi Kantor');

      final d = (await repo.loadDraft(id))!;
      d.items.firstWhere((i) => i.person != null).lineTotal = 18000;
      await repo.saveReceipt(d, replaceReceiptId: id);

      final kept = (await receiptDebts(id)).single;
      expect((kept.id, kept.person, kept.amount, kept.paid),
          (debt.id, 'Andi Kantor', 18000, 5000));
      // Ubah sekali lagi tetap jalan (cocok lewat catatan piutang).
      final again = (await repo.loadDraft(id))!..merchant = 'Alfa';
      await repo.saveReceipt(again, replaceReceiptId: id);
      expect((await receiptDebts(id)).single.id, debt.id);
    });

    test('dua orang, satu diganti nama → masing-masing tetap cocok', () async {
      final id = await repo.saveReceipt(draft(items: [
        item('Susu', 20000, cat: makanId),
        item('Kopi', 15000, person: 'Andi'),
        item('Teh', 8000, person: 'Budi'),
      ]));
      final list = await receiptDebts(id);
      for (final x in list) {
        await debts.addPayment(x.id, 1000);
      }
      await rename(list[1].id, 'Budi S');

      final d = (await repo.loadDraft(id))!;
      d.items.firstWhere((i) => i.person == 'Budi').lineTotal = 9000;
      await repo.saveReceipt(d, replaceReceiptId: id);
      final after = await receiptDebts(id);
      expect(after.map((x) => (x.id, x.person, x.amount)), [
        (list[0].id, 'Andi', 15000),
        (list[1].id, 'Budi S', 9000),
      ]);
    });

    test('piutang belum dicicil + diganti nama → dibuat ulang dengan nama Utang',
        () async {
      final id = await repo.saveReceipt(draft());
      final debt = (await receiptDebts(id)).single;
      await rename(debt.id, 'Andi K');
      final d = (await repo.loadDraft(id))!;
      await repo.saveReceipt(d, replaceReceiptId: id);
      final now = (await receiptDebts(id)).single;
      expect((now.person, now.amount), ('Andi K', 15000));
    });
  });
}
