// Tagihan rutin (CRUD + validasi) dan item jatuh tempo untuk pengingat:
// clamp tanggal 31, pergantian tahun, utang/paylater lunas tidak muncul.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late RecurringBillRepository repo;
  late WalletRepository wallets;
  late TransactionRepository txs;
  late DebtRepository debts;

  setUp(() {
    db = newTestDb();
    repo = RecurringBillRepository(db);
    wallets = WalletRepository(db);
    txs = TransactionRepository(db);
    debts = DebtRepository(db);
  });
  tearDown(() => db.close());

  group('aturan monthlyDueOnOrAfter', () {
    test('bulan ini jika belum lewat, termasuk hari ini', () {
      expect(monthlyDueOnOrAfter(10, DateTime(2026, 3, 5)), DateTime(2026, 3, 10));
      expect(monthlyDueOnOrAfter(5, DateTime(2026, 3, 5, 23)), DateTime(2026, 3, 5));
      expect(monthlyDueOnOrAfter(4, DateTime(2026, 3, 5)), DateTime(2026, 4, 4));
    });

    test('tanggal 31 di-clamp ke akhir bulan (Feb, kabisat, Apr)', () {
      expect(monthlyDueOnOrAfter(31, DateTime(2026, 2, 1)), DateTime(2026, 2, 28));
      expect(monthlyDueOnOrAfter(31, DateTime(2028, 2, 10)), DateTime(2028, 2, 29));
      expect(monthlyDueOnOrAfter(31, DateTime(2026, 4, 1)), DateTime(2026, 4, 30));
      // Lewat 28 Feb → 31 Maret.
      expect(monthlyDueOnOrAfter(31, DateTime(2026, 3, 1)), DateTime(2026, 3, 31));
      expect(monthlyDueOnOrAfter(30, DateTime(2026, 1, 31)), DateTime(2026, 2, 28));
    });

    test('pergantian tahun', () {
      expect(monthlyDueOnOrAfter(5, DateTime(2026, 12, 20)), DateTime(2027, 1, 5));
      expect(monthlyDueOnOrAfter(31, DateTime(2026, 12, 31)), DateTime(2026, 12, 31));
    });
  });

  group('CRUD tagihan', () {
    test('tambah, ubah, nonaktifkan, hapus', () async {
      final id = await repo.add(
          name: '  Kos ', amount: 1200000, walletId: bcaId, dayOfMonth: 5, categoryId: 3);
      var list = await repo.watchBills().first;
      expect(list.single.bill.name, 'Kos');
      expect(list.single.category?.name, 'Kos');
      expect(list.single.wallet.id, bcaId);
      expect(list.single.bill.active, isTrue);

      final bill = (await repo.getById(id))!;
      await repo.update(bill.copyWith(amount: 1300000, dayOfMonth: 31));
      expect((await repo.watchBill(id).first)!.bill.amount, 1300000);

      await repo.setActive(id, false);
      expect((await repo.getById(id))!.active, isFalse);

      await repo.delete(id);
      expect(await repo.watchBills().first, isEmpty);
      expect(await repo.watchBill(id).first, isNull);
    });

    test('urut: aktif dulu, lalu tanggal', () async {
      final a = await repo.add(name: 'A', amount: 1, walletId: cashId, dayOfMonth: 20);
      final b = await repo.add(name: 'B', amount: 1, walletId: cashId, dayOfMonth: 3, active: false);
      final c = await repo.add(name: 'C', amount: 1, walletId: cashId, dayOfMonth: 10);
      expect((await repo.watchBills().first).map((v) => v.id), [c, a, b]);
    });

    test('validasi', () async {
      Future<int> add({String name = 'Kos', int amount = 1000, int wallet = cashId, int day = 5, int? cat}) =>
          repo.add(name: name, amount: amount, walletId: wallet, dayOfMonth: day, categoryId: cat);
      for (final f in [
        () => add(name: ' '),
        () => add(name: 'x' * 41),
        () => add(amount: 0),
        () => add(day: 0),
        () => add(day: 32),
        () => add(wallet: 99),
        () => add(cat: 99),
        () => add(cat: gajiId), // kategori pemasukan
      ]) {
        await expectLater(f(), throwsA(isA<InvalidInputException>()));
      }
      await wallets.setArchived(gopayId, true);
      await expectLater(add(wallet: gopayId), throwsA(isA<InvalidInputException>()));
      expect(await repo.watchBills().first, isEmpty);
    });

    test('dompet yang punya tagihan tidak bisa dihapus', () async {
      await repo.add(name: 'Kos', amount: 1, walletId: gopayId, dayOfMonth: 5);
      await expectLater(wallets.delete(gopayId), throwsA(isA<WalletInUseException>()));
    });
  });

  group('item jatuh tempo', () {
    final today = DateTime(2026, 12, 20);

    test('tagihan aktif saja, jatuh tempo berikutnya ≥ hari ini', () async {
      final kos = await repo.add(name: 'Kos', amount: 1200000, walletId: bcaId, dayOfMonth: 5);
      final net = await repo.add(name: 'Internet', amount: 300000, walletId: bcaId, dayOfMonth: 31);
      await repo.add(name: 'Mati', amount: 1, walletId: bcaId, dayOfMonth: 25, active: false);

      final items = await repo.getDueItems(today);
      expect(items, [
        DueSource(
            key: 'bill:$net',
            title: 'Internet',
            amount: 300000,
            dueDate: DateTime(2026, 12, 31),
            kind: DueKind.bill),
        DueSource(
            key: 'bill:$kos',
            title: 'Kos',
            amount: 1200000,
            dueDate: DateTime(2027, 1, 5),
            kind: DueKind.bill),
      ]);
    });

    test('tagihan tanggal 31 di Februari → 28 Feb', () async {
      await repo.add(name: 'Net', amount: 1, walletId: bcaId, dayOfMonth: 31);
      final items = await repo.getDueItems(DateTime(2027, 2, 3));
      expect(items.single.dueDate, DateTime(2027, 2, 28));
    });

    test('utang & piutang belum lunas dengan jatuh tempo; lunas tidak muncul', () async {
      final mine = await debts.add(
          person: 'Budi', direction: DebtDirection.iOwe, amount: 200000, dueDate: DateTime(2026, 12, 22));
      final theirs = await debts.add(
          person: 'Sari', direction: DebtDirection.theyOweMe, amount: 50000, dueDate: DateTime(2026, 12, 21, 15));
      await debts.add(person: 'Tanpa tanggal', direction: DebtDirection.iOwe, amount: 1000);
      final paid = await debts.add(
          person: 'Lunas', direction: DebtDirection.iOwe, amount: 1000, dueDate: DateTime(2026, 12, 23));
      await debts.addPayment(mine, 50000);
      await debts.addPayment(paid, 1000);

      final items = await repo.getDueItems(today);
      expect(items, [
        DueSource(
            key: 'debt:$theirs',
            title: 'Tagih Sari',
            amount: 50000,
            dueDate: DateTime(2026, 12, 21),
            kind: DueKind.debt),
        DueSource(
            key: 'debt:$mine',
            title: 'Bayar utang ke Budi',
            amount: 150000,
            dueDate: DateTime(2026, 12, 22),
            kind: DueKind.debt),
      ]);
    });

    test('paylater berutang dengan dueDay; lunas/arsip/tanpa dueDay tidak muncul', () async {
      final spay = await wallets.add(name: 'SPayLater', kind: WalletKind.paylater, dueDay: 5);
      final lunas = await wallets.add(name: 'Kredivo', kind: WalletKind.paylater, dueDay: 25);
      final noDay = await wallets.add(name: 'Akulaku', kind: WalletKind.paylater);
      final arsip = await wallets.add(name: 'Lama', kind: WalletKind.paylater, dueDay: 10);
      for (final w in [spay, lunas, noDay, arsip]) {
        await txs.add(type: TxType.expense, amount: 80000, walletId: w, categoryId: makanId, date: today);
      }
      await txs.transfer(fromWalletId: bcaId, toWalletId: lunas, amount: 80000, date: today);
      await wallets.setArchived(arsip, true);
      // Dompet biasa yang minus juga tidak dihitung.
      await txs.add(type: TxType.expense, amount: 5000, walletId: cashId, categoryId: makanId, date: today);

      final items = await repo.getDueItems(today);
      expect(items, [
        DueSource(
            key: 'paylater:$spay',
            title: 'Bayar tagihan SPayLater',
            amount: 80000,
            dueDate: DateTime(2027, 1, 5),
            kind: DueKind.paylater),
      ]);

      // Lunas → hilang.
      await txs.transfer(fromWalletId: bcaId, toWalletId: spay, amount: 80000, date: today);
      expect(await repo.getDueItems(today), isEmpty);
    });

    test('dueItemsProvider realtime & ikut todayProvider', () async {
      final container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 20, 9)),
      ]);
      addTearDown(container.dispose);
      final sub = container.listen(dueItemsProvider, (_, __) {});
      expect(await container.read(dueItemsProvider.future), isEmpty);

      await container
          .read(recurringBillRepositoryProvider)
          .add(name: 'Kos', amount: 1000, walletId: cashId, dayOfMonth: 20);
      await Future<void>.delayed(Duration.zero);
      final items = await container.read(dueItemsProvider.future);
      expect(items.single.dueDate, DateTime(2026, 12, 20));
      expect(await container.read(recurringBillsProvider.future), hasLength(1));
      sub.close();
    });
  });
}
