// T-05 — Aturan uang, saldo, transfer, hapus transaksi & dompet (PRD §5)
// serta angka di kartu saldo Beranda (§6.3), Statistik (§6.6), Dompet (§6.8).
// Melengkapi wallet_transaction_repository_test.dart: fokus kasus batas.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repositories/test_db.dart';

const danaId = 4;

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
  Future<int> total() => wallets.watchTotalBalance().first;
  Future<MonthSummary> summary(DateTime m) => txs.watchMonthSummary(m).first;
  final march = DateTime(2026, 3);
  final d = DateTime(2026, 3, 10, 12);

  // ─── PRD §5: Uang selalu integer rupiah ────────────────────────────────
  group('PRD §5 uang integer rupiah', () {
    test('nominal ≤ 0 ditolak saat tambah, transfer, dan edit', () async {
      for (final amount in [0, -1, -50000]) {
        expect(
            () =>
                txs.add(type: TxType.expense, amount: amount, walletId: cashId),
            throwsA(isA<TxValidationException>()));
        expect(
            () => txs.transfer(
                fromWalletId: cashId, toWalletId: bcaId, amount: amount),
            throwsA(isA<TxValidationException>()));
      }
      final id = await txs.add(
          type: TxType.income, amount: 1, walletId: cashId, date: d);
      final tx = (await txs.getById(id))!;
      expect(() => txs.update(tx.copyWith(amount: -1)),
          throwsA(isA<TxValidationException>()));
      expect((await txs.getById(id))!.amount, 1);
    });

    test('nominal maks 11 digit dijumlah tepat (di atas 2^32 dan 2^53 aman)',
        () async {
      const max = 99999999999; // 11 digit (PRD §6.4)
      for (var i = 0; i < 100; i++) {
        await txs.add(
            type: TxType.income, amount: max, walletId: cashId, date: d);
      }
      await txs.add(type: TxType.expense, amount: 1, walletId: cashId, date: d);
      expect(await balanceOf(cashId), max * 100 - 1);
      expect(await total(), max * 100 - 1);
      final s = await summary(march);
      expect(s.income, 9999999999900);
      expect(s.expense, 1);
    });
  });

  // ─── PRD §5: Saldo dompet ──────────────────────────────────────────────
  group('PRD §5 saldo dompet', () {
    test('saldo awal saja (tanpa transaksi) = initialBalance', () async {
      final id = await wallets.add(
          name: 'Jago', kind: WalletKind.bank, initialBalance: 1250000);
      expect(await balanceOf(id), 1250000);
      expect(await total(), 1250000);
    });

    test('edit saldo awal menggeser saldo tanpa mengubah transaksi', () async {
      final id = await wallets.add(
          name: 'Jago', kind: WalletKind.bank, initialBalance: 100000);
      await txs.add(type: TxType.expense, amount: 30000, walletId: id, date: d);
      expect(await balanceOf(id), 70000);
      final w = (await wallets.getById(id))!;
      await wallets.update(w.copyWith(initialBalance: 500000));
      expect(await balanceOf(id), 470000);
    });

    test('saldo boleh minus (pengeluaran melebihi saldo tidak ditolak)',
        () async {
      // Tafsiran: PRD tidak melarang saldo negatif; data layer tidak memblokir.
      await txs.add(
          type: TxType.expense, amount: 5000, walletId: cashId, date: d);
      expect(await balanceOf(cashId), -5000);
    });

    test('rumus lengkap: transfer masuk & keluar di dompet yang sama',
        () async {
      final a = await wallets.add(
          name: 'A', kind: WalletKind.cash, initialBalance: 1000);
      await txs.add(type: TxType.income, amount: 200, walletId: a, date: d);
      await txs.add(type: TxType.expense, amount: 50, walletId: a, date: d);
      await txs.transfer(
          fromWalletId: a, toWalletId: bcaId, amount: 300, date: d);
      await txs.transfer(
          fromWalletId: gopayId, toWalletId: a, amount: 70, date: d);
      expect(await balanceOf(a), 1000 + 200 - 50 - 300 + 70);
      expect(await balanceOf(bcaId), 300);
      expect(await balanceOf(gopayId), -70);
    });

    test('transaksi di semua bulan & tanggal masa depan ikut saldo', () async {
      // Tafsiran: saldo = semua transaksi tercatat, tanpa melihat tanggal.
      await txs.add(
          type: TxType.income,
          amount: 100,
          walletId: cashId,
          date: DateTime(2020, 1, 1));
      await txs.add(
          type: TxType.income,
          amount: 10,
          walletId: cashId,
          date: DateTime(2099, 12, 31));
      expect(await balanceOf(cashId), 110);
    });

    test('provider lama walletBalancesProvider = saldo repository', () async {
      await txs.add(
          type: TxType.income, amount: 900, walletId: cashId, date: d);
      await txs.add(
          type: TxType.expense, amount: 100, walletId: cashId, date: d);
      await txs.transfer(
          fromWalletId: cashId, toWalletId: bcaId, amount: 300, date: d);
      final legacy = await db.watchWalletBalances().first;
      final fresh = await wallets.watchWallets().first;
      expect({for (final w in legacy) w.id: w.balance},
          {for (final w in fresh) w.id: w.balance});
    });
  });

  // ─── PRD §5: Total saldo ───────────────────────────────────────────────
  group('PRD §5 total saldo (dompet tidak diarsipkan)', () {
    test('transfer antar dompet aktif tidak mengubah total saldo', () async {
      await txs.add(
          type: TxType.income, amount: 1000000, walletId: bcaId, date: d);
      final before = await total();
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: cashId, amount: 250000, date: d);
      await txs.transfer(
          fromWalletId: cashId, toWalletId: gopayId, amount: 50000, date: d);
      expect(await total(), before);
    });

    test('saldo awal dompet arsip tidak dihitung; buka arsip → dihitung lagi',
        () async {
      final id = await wallets.add(
          name: 'Tabungan', kind: WalletKind.bank, initialBalance: 700000);
      expect(await total(), 700000);
      await wallets.setArchived(id, true);
      expect(await total(), 0);
      expect(await balanceOf(id), 700000); // saldonya sendiri tetap
      await wallets.setArchived(id, false);
      expect(await total(), 700000);
    });

    test('transfer ke dompet arsip mengurangi total saldo', () async {
      // Tafsiran literal PRD: total = Σ saldo dompet aktif, jadi uang yang
      // dipindah ke dompet arsip "keluar" dari total.
      await txs.add(
          type: TxType.income, amount: 1000, walletId: cashId, date: d);
      // Transfer baru ke dompet arsip ditolak, jadi transfer dulu lalu arsip.
      await txs.transfer(
          fromWalletId: cashId, toWalletId: danaId, amount: 400, date: d);
      await wallets.setArchived(danaId, true);
      expect(await total(), 600);
      expect(await balanceOf(danaId), 400);
    });

    test('totalBalanceProvider realtime setelah transfer & hapus', () async {
      final container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => d),
      ]);
      addTearDown(container.dispose);
      final sub = container.listen(totalBalanceProvider, (_, __) {});
      addTearDown(sub.close);
      final repo = container.read(transactionRepositoryProvider);
      final id = await repo.add(
          type: TxType.expense, amount: 300, walletId: cashId, date: d);
      await repo.transfer(
          fromWalletId: cashId, toWalletId: bcaId, amount: 100, date: d);
      await pumpEventQueue();
      expect(container.read(totalBalanceProvider).value, -300);
      await repo.delete(id);
      await pumpEventQueue();
      expect(container.read(totalBalanceProvider).value, 0);
    });
  });

  // ─── PRD §5: Transfer tidak dihitung sebagai pengeluaran di statistik ──
  group('PRD §5 transfer bukan pengeluaran (Beranda §6.3, Statistik §6.6)', () {
    test('ringkasan bulan & per kategori mengabaikan transfer', () async {
      await txs.add(
          type: TxType.expense,
          amount: 20000,
          walletId: cashId,
          categoryId: makanId,
          date: d);
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: cashId, amount: 500000, date: d);
      expect(
          await summary(march), const MonthSummary(income: 0, expense: 20000));
      final byCat = await txs.watchExpenseByCategory(march).first;
      expect(byCat.single.category.id, makanId);
      expect(byCat.single.total, 20000);
    });

    test('bulan yang isinya hanya transfer → ringkasan 0', () async {
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: cashId, amount: 500000, date: d);
      expect(await summary(march), const MonthSummary(income: 0, expense: 0));
      expect(await txs.watchExpenseByCategory(march).first, isEmpty);
    });

    test('kategori yang dikirim untuk transfer dibuang (tetap null)', () async {
      final id = await txs.add(
          type: TxType.transfer,
          amount: 100,
          walletId: cashId,
          toWalletId: bcaId,
          categoryId: makanId,
          date: d);
      expect((await txs.getById(id))!.categoryId, isNull);
      expect(await txs.watchExpenseByCategory(march).first, isEmpty);
    });

    test('tengah malam: 23:59:59 akhir bulan vs 00:00 bulan baru', () async {
      await txs.add(
          type: TxType.expense,
          amount: 1,
          walletId: cashId,
          date: DateTime(2026, 3, 31, 23, 59, 59));
      await txs.add(
          type: TxType.expense,
          amount: 10,
          walletId: cashId,
          date: DateTime(2026, 4, 1));
      await txs.add(
          type: TxType.expense,
          amount: 100,
          walletId: cashId,
          date: DateTime(2026, 2, 28, 23, 59, 59));
      expect((await summary(march)).expense, 1);
      expect((await summary(DateTime(2026, 4))).expense, 10);
      expect((await summary(DateTime(2026, 2))).expense, 100);
    });

    test('tanggal UTC disimpan & dikelompokkan per bulan lokal', () async {
      final local = DateTime(2026, 4, 1, 0, 30);
      await txs.add(
          type: TxType.expense,
          amount: 7,
          walletId: cashId,
          date: local.toUtc());
      expect((await summary(DateTime(2026, 4))).expense, 7);
      expect((await summary(march)).expense, 0);
      // Argumen bulan berupa UTC juga dinormalisasi ke lokal.
      expect((await summary(local.toUtc())).expense, 7);
    });
  });

  // ─── Edit transaksi (PRD §6.4) ─────────────────────────────────────────
  group('PRD §5/§6.4 edit tipe transaksi', () {
    test(
        'expense → transfer: saldo asal tetap, tujuan bertambah, '
        'keluar dari statistik, kategori dibersihkan', () async {
      final id = await txs.add(
          type: TxType.expense,
          amount: 40000,
          walletId: cashId,
          categoryId: makanId,
          date: d);
      final totalBefore = await total();
      final tx = (await txs.getById(id))!;
      await txs.update(
          tx.copyWith(type: TxType.transfer, toWalletId: const Value(bcaId)));

      final saved = (await txs.getById(id))!;
      expect(saved.categoryId, isNull);
      expect(saved.toWalletId, bcaId);
      expect(await balanceOf(cashId), -40000);
      expect(await balanceOf(bcaId), 40000);
      // Dulu pengeluaran (total −40rb), sekarang perpindahan (total 0).
      expect(await total(), totalBefore + 40000);
      expect(await summary(march), const MonthSummary(income: 0, expense: 0));
      expect(await txs.watchExpenseByCategory(march).first, isEmpty);
    });

    test(
        'expense → transfer tanpa tujuan / ke dompet sama ditolak, data lama '
        'utuh', () async {
      final id = await txs.add(
          type: TxType.expense,
          amount: 40000,
          walletId: cashId,
          categoryId: makanId,
          date: d);
      final tx = (await txs.getById(id))!;
      expect(() => txs.update(tx.copyWith(type: TxType.transfer)),
          throwsA(isA<TxValidationException>()));
      expect(
          () => txs.update(tx.copyWith(
              type: TxType.transfer, toWalletId: const Value(cashId))),
          throwsA(isA<TxValidationException>()));
      expect(await txs.getById(id), tx);
    });

    test(
        'transfer → expense: tujuan kembali, toWalletId dibersihkan, '
        'masuk statistik', () async {
      final id = await txs.transfer(
          fromWalletId: cashId, toWalletId: bcaId, amount: 15000, date: d);
      final tx = (await txs.getById(id))!;
      await txs.update(
          tx.copyWith(type: TxType.expense, categoryId: const Value(makanId)));
      final saved = (await txs.getById(id))!;
      expect(saved.toWalletId, isNull);
      expect(saved.categoryId, makanId);
      expect(await balanceOf(bcaId), 0);
      expect(await balanceOf(cashId), -15000);
      expect((await summary(march)).expense, 15000);
      // Dompet tujuan lama tidak lagi "dipakai" → boleh dihapus.
      expect(await wallets.isInUse(bcaId), isFalse);
    });

    test('pindah tanggal ke bulan lain memindahkan ringkasannya', () async {
      final id = await txs.add(
          type: TxType.expense, amount: 500, walletId: cashId, date: d);
      final tx = (await txs.getById(id))!;
      await txs.update(tx.copyWith(date: DateTime(2026, 4, 2)));
      expect((await summary(march)).expense, 0);
      expect((await summary(DateTime(2026, 4))).expense, 500);
    });

    test('edit transaksi yang sudah dihapus ditolak', () async {
      final id = await txs.add(
          type: TxType.expense, amount: 500, walletId: cashId, date: d);
      final tx = (await txs.getById(id))!;
      await txs.delete(id);
      expect(() => txs.update(tx), throwsA(isA<TxValidationException>()));
      expect(await txs.getById(id), isNull); // tidak "hidup lagi"
    });
  });

  // ─── PRD §5: Hapus transaksi = hard delete + Urungkan ──────────────────
  group('PRD §5 hapus transaksi (hard delete + Urungkan)', () {
    test('hapus transfer memulihkan kedua saldo; Urungkan mengembalikannya',
        () async {
      final id = await txs.transfer(
          fromWalletId: cashId, toWalletId: bcaId, amount: 8000, date: d);
      final deleted = await txs.delete(id);
      expect(await balanceOf(cashId), 0);
      expect(await balanceOf(bcaId), 0);
      final rows = await db.select(db.transactions).get();
      expect(rows, isEmpty); // benar-benar terhapus, bukan soft delete

      await txs.restore(deleted!);
      expect(await balanceOf(cashId), -8000);
      expect(await balanceOf(bcaId), 8000);
      expect((await txs.getById(id))!.toWalletId, bcaId);
    });

    test('hapus dua kali aman (kedua kali null)', () async {
      final id = await txs.add(
          type: TxType.expense, amount: 1, walletId: cashId, date: d);
      expect(await txs.delete(id), isNotNull);
      expect(await txs.delete(id), isNull);
    });
  });

  // ─── PRD §5: Dompet bertransaksi tidak bisa dihapus, hanya diarsipkan ──
  group('PRD §5 hapus dompet', () {
    test('dompet tujuan transfer tidak bisa dihapus; transaksi & saldo utuh',
        () async {
      await txs.transfer(
          fromWalletId: cashId, toWalletId: gopayId, amount: 2000, date: d);
      expect(
          () => wallets.delete(gopayId), throwsA(isA<WalletInUseException>()));
      expect(await wallets.getById(gopayId), isNotNull);
      expect(await balanceOf(gopayId), 2000);
      expect(await txs.getTransactions(const TxFilter()), hasLength(1));
    });

    test('arsipkan dompet tujuan: riwayat transfer tetap tampil lengkap',
        () async {
      await txs.transfer(
          fromWalletId: cashId, toWalletId: gopayId, amount: 2000, date: d);
      await wallets.setArchived(gopayId, true);
      final view = (await txs.getTransactions(const TxFilter())).single;
      expect(view.toWallet!.id, gopayId);
      expect(view.toWallet!.archived, isTrue);
      expect(await balanceOf(cashId), -2000);
    });

    test('setelah semua transaksinya dihapus, dompet boleh dihapus', () async {
      final id = await txs.transfer(
          fromWalletId: cashId, toWalletId: gopayId, amount: 2000, date: d);
      await txs.delete(id);
      await wallets.delete(gopayId);
      expect(await wallets.getById(gopayId), isNull);
    });

    test('dompet yang diarsipkan tetap tidak bisa dihapus jika ada transaksi',
        () async {
      await txs.add(type: TxType.expense, amount: 1, walletId: danaId, date: d);
      await wallets.setArchived(danaId, true);
      expect(
          () => wallets.delete(danaId), throwsA(isA<WalletInUseException>()));
    });
  });
}
