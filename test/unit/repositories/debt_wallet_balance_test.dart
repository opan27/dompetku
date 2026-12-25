// Saldo dompet + utang/piutang ber-dompet (v6): 4 skenario arah × dibuat/
// dibayar, struk dengan split, hapus/urungkan memulihkan saldo, mutasi
// bukan pemasukan/pengeluaran, baris netral Riwayat.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/models.dart';
import 'package:dompetku/data/repositories/debt_repository.dart';
import 'package:dompetku/data/repositories/receipt_repository.dart';
import 'package:dompetku/data/repositories/transaction_repository.dart';
import 'package:dompetku/data/repositories/wallet_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late DebtRepository debts;
  late WalletRepository wallets;
  late TransactionRepository txs;
  final day = DateTime(2026, 12, 18, 10);

  setUp(() async {
    db = newTestDb();
    debts = DebtRepository(db);
    wallets = WalletRepository(db);
    txs = TransactionRepository(db);
    // Modal awal BCA 1.000.000, Cash 0.
    await (db.update(db.wallets)..where((w) => w.id.equals(bcaId)))
        .write(const WalletsCompanion(initialBalance: Value(1000000)));
  });
  tearDown(() => db.close());

  Future<int> balance(int walletId) async =>
      (await wallets.watchWallets(includeArchived: true).first)
          .singleWhere((w) => w.id == walletId)
          .balance;

  Future<MonthSummary> month() => txs.watchMonthSummary(day).first;

  group('4 skenario saldo', () {
    test('piutang dibuat → saldo berkurang; dibayar → bertambah', () async {
      final id = await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId,
          createdAt: day);
      expect(await balance(bcaId), 900000);
      await debts.addPayment(id, 40000, date: day, walletId: bcaId);
      expect(await balance(bcaId), 940000);
      // Cicilan boleh masuk ke dompet lain.
      await debts.addPayment(id, 60000, date: day, walletId: cashId);
      expect(await balance(bcaId), 940000);
      expect(await balance(cashId), 60000);
    });

    test('utang dibuat → saldo bertambah; dibayar → berkurang', () async {
      final id = await debts.add(
          person: 'Budi',
          direction: DebtDirection.iOwe,
          amount: 200000,
          walletId: bcaId,
          createdAt: day);
      expect(await balance(bcaId), 1200000);
      await debts.addPayment(id, 50000, date: day, walletId: bcaId);
      expect(await balance(bcaId), 1150000);
      final pid = await debts.markPaid(id, date: day);
      expect(await balance(bcaId), 1000000, reason: 'lunas default dompet utang');
      final p = await (db.select(db.debtPayments)
            ..where((x) => x.id.equals(pid!)))
          .getSingle();
      expect(p.walletId, bcaId);
    });

    test('tanpa dompet = perilaku lama (saldo tetap)', () async {
      final id = await debts.add(
          person: 'Cici', direction: DebtDirection.theyOweMe, amount: 50000);
      await debts.addPayment(id, 50000);
      expect(await balance(bcaId), 1000000);
      expect(await debts.getMovements(), isEmpty);
    });

    test('bukan pemasukan/pengeluaran: ringkasan bulan tetap 0', () async {
      final a = await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId,
          createdAt: day);
      await debts.addPayment(a, 100000, date: day, walletId: bcaId);
      await debts.add(
          person: 'Budi',
          direction: DebtDirection.iOwe,
          amount: 30000,
          walletId: cashId,
          createdAt: day);
      final m = await month();
      expect((m.income, m.expense), (0, 0));
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('hapus utang / cicilan memulihkan saldo; urungkan cicilan persis',
        () async {
      final id = await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId,
          createdAt: day);
      final pid = await debts.addPayment(id, 30000, date: day, walletId: cashId);
      final p = await (db.select(db.debtPayments)
            ..where((x) => x.id.equals(pid)))
          .getSingle();
      await debts.deletePayment(pid);
      expect(await balance(cashId), 0);
      await debts.restorePayment(p);
      expect(await balance(cashId), 30000);
      expect((await debts.watchDebt(id).first)!.debt.paid, 30000);

      await debts.delete(id);
      expect(await balance(bcaId), 1000000);
      expect(await balance(cashId), 0);
    });

    test('ubah dompet & lepas dompet', () async {
      final id = await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId);
      await debts.update(
          id: id,
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: const Value(cashId));
      expect((await balance(bcaId), await balance(cashId)), (1000000, -100000));
      await debts.update(
          id: id,
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000);
      expect(await balance(cashId), -100000, reason: 'absen = dompet tetap');
      await debts.update(
          id: id,
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: const Value(null));
      expect(await balance(cashId), 0);
    });

    test('arah terkunci kalau pakai dompet / sudah dicicil', () async {
      Future<void> flip(int id) => debts.update(
          id: id, person: 'Andi', direction: DebtDirection.iOwe, amount: 100000);
      Future<int> add({int? walletId}) => debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: walletId);

      final withWallet = await add(walletId: bcaId);
      await expectLater(flip(withWallet), throwsA(isA<InvalidInputException>()));
      expect(await balance(bcaId), 900000);

      final plain = await add();
      final pid = await debts.addPayment(plain, 10000);
      await expectLater(flip(plain), throwsA(isA<InvalidInputException>()));
      // Cicilan dihapus → boleh dibalik lagi.
      await debts.deletePayment(pid);
      await flip(plain);
      expect((await debts.watchDebt(plain).first)!.debt.direction, DebtDirection.iOwe);
    });

    test('dompet arsip ditolak untuk catatan baru', () async {
      await wallets.setArchived(gopayId, true);
      expect(
          () => debts.add(
              person: 'X',
              direction: DebtDirection.iOwe,
              amount: 1000,
              walletId: gopayId),
          throwsA(isA<InvalidInputException>()));
    });
  });

  group('struk dengan split', () {
    late ReceiptRepository receipts;
    setUp(() => receipts = ReceiptRepository(db, clock: () => day));

    ReceiptDraft draft({int walletId = bcaId}) => ReceiptDraft(
          merchant: 'Indomaret',
          purchasedAt: day,
          walletId: walletId,
          items: [
            ReceiptItemDraft(name: 'Nasi', unitPrice: 50000, categoryId: makanId),
            ReceiptItemDraft(name: 'Kopi', unitPrice: 25800, personName: 'Andi'),
          ],
        );

    test('saldo turun pas total struk; detail "Total keluar" benar', () async {
      final id = await receipts.saveReceipt(draft());
      expect(await balance(bcaId), 1000000 - 75800);
      final debt = await db.select(db.debts).getSingle();
      expect((debt.walletId, debt.createdAt), (bcaId, day));
      final detail = (await receipts.getReceiptDetail(id))!;
      expect(detail.walletOutflow, 75800);
      // Hanya bagian sendiri yang jadi pengeluaran.
      expect((await month()).expense, 50000);

      // Andi bayar → saldo naik.
      await debts.addPayment(debt.id, 25800, date: day, walletId: bcaId);
      expect(await balance(bcaId), 1000000 - 50000);
    });

    test('hapus & urungkan struk memulihkan saldo persis', () async {
      final id = await receipts.saveReceipt(draft());
      final debt = await db.select(db.debts).getSingle();
      await debts.addPayment(debt.id, 10000, date: day, walletId: cashId);
      final snap = await receipts.deleteReceipt(id);
      expect((await balance(bcaId), await balance(cashId)), (1000000, 0));
      await receipts.restoreReceipt(snap!);
      expect((await balance(bcaId), await balance(cashId)),
          (1000000 - 75800, 10000));
    });

    test('ubah dompet struk → piutang ikut pindah', () async {
      final id = await receipts.saveReceipt(draft());
      final debt = await db.select(db.debts).getSingle();
      await debts.addPayment(debt.id, 5000, date: day);
      await receipts.saveReceipt(draft(walletId: cashId)..id = id,
          replaceReceiptId: id);
      expect((await balance(bcaId), await balance(cashId)), (1000000, -75800));
      expect((await db.select(db.debts).getSingle()).walletId, cashId);
    });

    test('struk lama (piutang tanpa dompet) diubah → saldo tidak berubah retroaktif',
        () async {
      final id = await receipts.saveReceipt(draft());
      // Simulasi data sebelum v6: piutang struk tanpa dompet, sudah dicicil
      // tanpa dompet.
      await db.customStatement('UPDATE debts SET wallet_id = NULL');
      final debt = await db.select(db.debts).getSingle();
      await debts.addPayment(debt.id, 5000, date: day);
      final before = await balance(bcaId);
      expect(before, 1000000 - 50000);

      await receipts.saveReceipt(draft()..merchant = 'Indomaret Cikini'..id = id,
          replaceReceiptId: id);
      expect(await balance(bcaId), before);
      expect((await db.select(db.debts).getSingle()).walletId, isNull);
      expect(await debts.getMovements(), isEmpty);
    });

    test('struk lama tanpa cicilan diubah → piutang dibuat ulang tetap tanpa dompet',
        () async {
      final id = await receipts.saveReceipt(draft());
      await db.customStatement('UPDATE debts SET wallet_id = NULL');
      final before = await balance(bcaId);
      await receipts.saveReceipt(draft()..id = id, replaceReceiptId: id);
      expect(await balance(bcaId), before);
      expect((await db.select(db.debts).getSingle()).walletId, isNull);
    });

    test('hasTime tersimpan & dimuat ulang', () async {
      final id = await receipts.saveReceipt(draft()..hasTime = false);
      expect((await receipts.loadDraft(id))!.hasTime, isFalse);
      final id2 = await receipts.saveReceipt(
          draft()..purchasedAt = DateTime(2026, 12, 18));
      expect((await receipts.getReceiptDetail(id2))!.receipt.hasTime, isTrue,
          reason: 'jam 00.00 asli tetap punya jam');
    });
  });

  group('mutasi Riwayat', () {
    test('label, arah, urutan & filter', () async {
      final a = await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId,
          createdAt: day);
      await debts.addPayment(a, 40000,
          date: day.add(const Duration(hours: 1)), walletId: cashId);
      final b = await debts.add(
          person: 'Budi',
          direction: DebtDirection.iOwe,
          amount: 30000,
          walletId: bcaId,
          createdAt: day.subtract(const Duration(days: 1)));
      await debts.addPayment(b, 30000,
          date: day.add(const Duration(hours: 2)), walletId: bcaId);

      final all = await debts.getMovements();
      expect(all.map((m) => (m.label, m.signedAmount, m.wallet.name)), [
        ('Bayar utang ke Budi', -30000, 'BCA'),
        ('Andi bayar', 40000, 'Cash'),
        ('Dipinjamkan ke Andi', -100000, 'BCA'),
        ('Pinjam dari Budi', 30000, 'BCA'),
      ]);
      expect(
          await debts.getMovements(const DebtMovementFilter(walletId: cashId)),
          hasLength(1));
      expect(
          (await debts.getMovements(const DebtMovementFilter(query: 'budi')))
              .length,
          2);
      expect(
          DebtMovementFilter.fromTxFilter(
              const TxFilter(type: TxType.expense)),
          isNull);
    });

    test('mergeHistory: halaman belum habis → mutasi lebih lama ditahan', () async {
      for (final h in [12, 10]) {
        await txs.add(
            type: TxType.expense,
            amount: 1000,
            walletId: bcaId,
            categoryId: makanId,
            date: day.copyWith(hour: h));
      }
      for (final (person, h) in [('A', 13), ('B', 10), ('C', 9)]) {
        await debts.add(
            person: person,
            direction: DebtDirection.theyOweMe,
            amount: 1000,
            walletId: bcaId,
            createdAt: day.copyWith(hour: h));
      }
      final list = await txs.getTransactions(const TxFilter());
      final moves = await debts.getMovements();
      String who(HistoryEntry e) => switch (e) {
            TxHistoryEntry(:final tx) => 'tx${tx.tx.date.hour}',
            DebtMovementHistoryEntry(:final movement) => movement.person,
          };
      // Batas = transaksi terakhir yang dimuat (10.00): tanggal sama ikut,
      // lebih lama (C 09.00) menunggu halaman berikutnya.
      expect(mergeHistory(list, moves, hasMoreTx: true).map(who),
          ['A', 'tx12', 'tx10', 'B']);
      expect(mergeHistory(list, moves).map(who),
          ['A', 'tx12', 'tx10', 'B', 'C']);
    });

    test('gabung transaksi & mutasi; net hari tidak termasuk mutasi', () async {
      await txs.add(
          type: TxType.expense,
          amount: 20000,
          walletId: bcaId,
          categoryId: makanId,
          date: day);
      await debts.add(
          person: 'Andi',
          direction: DebtDirection.theyOweMe,
          amount: 100000,
          walletId: bcaId,
          createdAt: day.add(const Duration(minutes: 5)));
      final list = await txs.getTransactions(const TxFilter());
      final merged = mergeHistory(list, await debts.getMovements());
      expect(merged.first, isA<DebtMovementHistoryEntry>());
      final groups = groupHistoryByDay(merged);
      expect(groups.single.entries, hasLength(2));
      expect(groups.single.net, -20000);
    });
  });
}
