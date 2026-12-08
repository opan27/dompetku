import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late WalletRepository wallets;
  late TransactionRepository txs;

  setUp(() {
    db = newTestDb();
    wallets = WalletRepository(db);
    txs = TransactionRepository(db);
  });
  tearDown(() => db.close());

  Future<int> balanceOf(int id) async =>
      (await wallets.watchWallets(includeArchived: true).first)
          .firstWhere((w) => w.id == id)
          .balance;

  group('WalletRepository', () {
    test('tambah, edit, arsip, hapus dompet kosong', () async {
      final id = await wallets.add(
          name: '  Jago ', kind: WalletKind.bank, initialBalance: 50000);
      var w = await wallets.getById(id);
      expect(w!.name, 'Jago');
      expect(await balanceOf(id), 50000);

      await wallets.update(w.copyWith(name: 'Bank Jago', color: '#FFFFFF'));
      w = await wallets.getById(id);
      expect(w!.name, 'Bank Jago');
      expect(w.color, '#FFFFFF');

      await wallets.setArchived(id, true);
      final aktif = await wallets.watchWallets().first;
      expect(aktif.map((e) => e.id), isNot(contains(id)));
      final semua = await wallets.watchWallets(includeArchived: true).first;
      expect(semua.map((e) => e.id), contains(id));

      await wallets.delete(id);
      expect(await wallets.getById(id), isNull);
    });

    test('nama kosong ditolak', () async {
      expect(() => wallets.add(name: '  ', kind: WalletKind.cash),
          throwsA(isA<InvalidInputException>()));
    });

    test('dompet yang punya transaksi tidak bisa dihapus', () async {
      await txs.add(type: TxType.expense, amount: 1000, walletId: cashId);
      expect(
          () => wallets.delete(cashId), throwsA(isA<WalletInUseException>()));
      // Dompet tujuan transfer juga terhitung dipakai.
      await txs.transfer(fromWalletId: bcaId, toWalletId: gopayId, amount: 5);
      expect(await wallets.isInUse(gopayId), isTrue);
      expect(await wallets.getById(cashId), isNotNull);
    });

    test('saldo = awal + masuk − keluar − transfer keluar + transfer masuk',
        () async {
      final a = await wallets.add(
          name: 'A', kind: WalletKind.cash, initialBalance: 100000);
      final b = await wallets.add(
          name: 'B', kind: WalletKind.bank, initialBalance: 20000);
      await txs.add(type: TxType.income, amount: 50000, walletId: a);
      await txs.add(type: TxType.expense, amount: 30000, walletId: a);
      await txs.transfer(fromWalletId: a, toWalletId: b, amount: 15000);

      expect(await balanceOf(a), 100000 + 50000 - 30000 - 15000);
      expect(await balanceOf(b), 20000 + 15000);
    });

    test('total saldo hanya dompet yang tidak diarsipkan', () async {
      await txs.add(type: TxType.income, amount: 10000, walletId: cashId);
      await txs.add(type: TxType.income, amount: 7000, walletId: bcaId);
      expect(await wallets.watchTotalBalance().first, 17000);
      await wallets.setArchived(bcaId, true);
      expect(await wallets.watchTotalBalance().first, 10000);
    });

    test('stream saldo update realtime setelah transaksi disimpan', () async {
      final emitted = <int>[];
      final sub = wallets.watchTotalBalance().listen(emitted.add);
      await pumpEventQueue();
      await txs.add(type: TxType.income, amount: 2500, walletId: cashId);
      await pumpEventQueue();
      await sub.cancel();
      expect(emitted.first, 0);
      expect(emitted.last, 2500);
    });
  });

  group('TransactionRepository', () {
    test('tambah lalu baca lengkap dengan kategori & dompet', () async {
      final id = await txs.add(
        type: TxType.expense,
        amount: 25000,
        walletId: cashId,
        categoryId: makanId,
        note: ' Nasi padang ',
        date: DateTime(2026, 3, 10, 12),
      );
      final view = await txs.watchById(id).first;
      expect(view!.tx.amount, 25000);
      expect(view.tx.note, 'Nasi padang');
      expect(view.category!.name, 'Makan');
      expect(view.wallet.name, 'Cash');
      expect(view.toWallet, isNull);
    });

    test('validasi: nominal 0, transfer ke dompet sama / tanpa tujuan',
        () async {
      expect(() => txs.add(type: TxType.expense, amount: 0, walletId: cashId),
          throwsA(isA<TxValidationException>()));
      expect(
          () => txs.transfer(
              fromWalletId: cashId, toWalletId: cashId, amount: 1000),
          throwsA(isA<TxValidationException>()));
      expect(() => txs.add(type: TxType.transfer, amount: 10, walletId: cashId),
          throwsA(isA<TxValidationException>()));
    });

    test('transfer tanpa kategori dan menyertakan dompet tujuan', () async {
      final id = await txs.add(
          type: TxType.transfer,
          amount: 5000,
          walletId: cashId,
          toWalletId: bcaId,
          categoryId: makanId);
      final view = await txs.watchById(id).first;
      expect(view!.tx.categoryId, isNull);
      expect(view.toWallet!.name, 'BCA');
    });

    test('edit transaksi mengubah saldo', () async {
      final id =
          await txs.add(type: TxType.expense, amount: 10000, walletId: cashId);
      final tx = (await txs.getById(id))!;
      await txs.update(tx.copyWith(amount: 4000, walletId: bcaId));
      expect(await balanceOf(cashId), 0);
      expect(await balanceOf(bcaId), -4000);

      // Ubah jadi pemasukan: toWalletId dibersihkan.
      await txs.update(tx.copyWith(type: TxType.income, amount: 4000));
      expect(await balanceOf(cashId), 4000);
      expect(() => txs.update(tx.copyWith(amount: 0)),
          throwsA(isA<TxValidationException>()));
    });

    test('hapus mengembalikan objek dan restore memulihkan (Urungkan)',
        () async {
      final id = await txs.add(
          type: TxType.expense,
          amount: 12000,
          walletId: cashId,
          categoryId: makanId,
          note: 'Kopi');
      final deleted = await txs.delete(id);
      expect(deleted!.id, id);
      expect(await txs.getById(id), isNull);
      expect(await balanceOf(cashId), 0);

      await txs.restore(deleted);
      final back = await txs.getById(id);
      expect(back, deleted);
      expect(await balanceOf(cashId), -12000);

      expect(await txs.delete(9999), isNull);
    });

    test('daftar: urut terbaru, filter tipe/sumber/dompet, cari, pagination',
        () async {
      await txs.add(
          type: TxType.expense,
          amount: 1,
          walletId: cashId,
          categoryId: makanId,
          note: 'bakso',
          date: DateTime(2026, 3, 1));
      await txs.add(
          type: TxType.income,
          amount: 2,
          walletId: bcaId,
          categoryId: gajiId,
          date: DateTime(2026, 3, 2));
      await txs.add(
          type: TxType.expense,
          amount: 3,
          walletId: gopayId,
          categoryId: transportId,
          source: TxSource.auto,
          date: DateTime(2026, 3, 3));
      await txs.transfer(
          fromWalletId: cashId,
          toWalletId: gopayId,
          amount: 4,
          date: DateTime(2026, 3, 4));

      List<int> amounts(List<TxView> l) => l.map((v) => v.tx.amount).toList();
      Future<List<int>> q(TxFilter f) async =>
          amounts(await txs.getTransactions(f));

      expect(await q(const TxFilter()), [4, 3, 2, 1]);
      expect(await q(const TxFilter(type: TxType.expense)), [3, 1]);
      expect(await q(const TxFilter(source: TxSource.auto)), [3]);
      expect(await q(const TxFilter(walletId: gopayId)), [4, 3]);
      expect(await q(const TxFilter(query: 'BAKSO')), [1]);
      expect(await q(const TxFilter(query: 'transport')), [3]);
      expect(await q(const TxFilter(query: 'BCA')), [2]);
      expect(await q(const TxFilter(limit: 2, offset: 1)), [3, 2]);
      expect(
          await q(
              TxFilter(from: DateTime(2026, 3, 2), to: DateTime(2026, 3, 4))),
          [3, 2]);
      expect(amounts(await txs.watchRecent(limit: 2).first), [4, 3]);
    });

    test('ringkasan bulan: transfer tidak dihitung, bulan lain diabaikan',
        () async {
      await txs.add(
          type: TxType.income,
          amount: 3000000,
          walletId: bcaId,
          date: DateTime(2026, 3, 1));
      await txs.add(
          type: TxType.expense,
          amount: 50000,
          walletId: cashId,
          date: DateTime(2026, 3, 31, 23, 59));
      await txs.transfer(
          fromWalletId: bcaId,
          toWalletId: cashId,
          amount: 100000,
          date: DateTime(2026, 3, 5));
      await txs.add(
          type: TxType.expense,
          amount: 999,
          walletId: cashId,
          date: DateTime(2026, 4, 1));

      final s = await txs.watchMonthSummary(DateTime(2026, 3)).first;
      expect(s, const MonthSummary(income: 3000000, expense: 50000));
      expect(s.net, 2950000);
    });

    test('streak dari transaksi berturut-turut', () async {
      final today = DateTime(2026, 3, 10, 9);
      for (final d in [10, 9, 8, 6]) {
        await txs.add(
            type: TxType.expense,
            amount: 1,
            walletId: cashId,
            date: DateTime(2026, 3, d, 20));
      }
      expect(await txs.watchStreak(() => today).first, 3);
      expect(await txs.watchStreak(() => DateTime(2026, 3, 11)).first, 3);
      expect(await txs.watchStreak(() => DateTime(2026, 3, 12)).first, 0);
    });
  });
}
