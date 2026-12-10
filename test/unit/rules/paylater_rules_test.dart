// Aturan paylater (PRD §5 "Paylater" & "Aturan bisnis"): saldo non-paylater,
// utang, uang bebas, sisa limit, validasi limit/jatuh tempo, bayar tagihan
// = transfer, belanja paylater = pengeluaran biasa.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/data/stats_providers.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../repositories/test_db.dart';

void main() {
  late AppDatabase db;
  late WalletRepository wallets;
  late TransactionRepository txs;
  final day = DateTime(2026, 12, 5, 10);

  setUp(() {
    db = newTestDb();
    wallets = WalletRepository(db);
    txs = TransactionRepository(db);
  });
  tearDown(() => db.close());

  Future<int> spend(int walletId, int amount) => txs.add(
      type: TxType.expense,
      amount: amount,
      walletId: walletId,
      categoryId: makanId,
      date: day);

  Future<WalletWithBalance> walletOf(int id) async =>
      (await wallets.watchWallet(id).first)!;

  group('tambah/edit dompet paylater', () {
    test('limit & jatuh tempo tersimpan untuk paylater', () async {
      final id = await wallets.add(
          name: 'SPayLater',
          kind: WalletKind.paylater,
          creditLimit: 2000000,
          dueDay: 25);
      final w = (await wallets.getById(id))!;
      expect(w.kind, WalletKind.paylater);
      expect(w.creditLimit, 2000000);
      expect(w.dueDay, 25);
    });

    test('limit & jatuh tempo boleh kosong', () async {
      final id = await wallets.add(name: 'Kredivo', kind: WalletKind.paylater);
      final w = (await wallets.getById(id))!;
      expect(w.creditLimit, isNull);
      expect(w.dueDay, isNull);
    });

    test('jenis lain: limit & jatuh tempo diabaikan (null)', () async {
      final id = await wallets.add(
          name: 'Jago', kind: WalletKind.bank, creditLimit: 5000, dueDay: 3);
      final w = (await wallets.getById(id))!;
      expect(w.creditLimit, isNull);
      expect(w.dueDay, isNull);
    });

    test('validasi: limit ≤ 0 dan jatuh tempo di luar 1–28 ditolak', () async {
      for (final (limit, due) in [
        (0, null),
        (-1, null),
        (null, 0),
        (null, 29)
      ]) {
        await expectLater(
          wallets.add(
              name: 'X',
              kind: WalletKind.paylater,
              creditLimit: limit,
              dueDay: due),
          throwsA(isA<InvalidInputException>()),
          reason: 'limit $limit, due $due',
        );
      }
      for (final due in [1, 28]) {
        await wallets.add(name: 'Ok', kind: WalletKind.paylater, dueDay: due);
      }
    });

    test('CHECK di DB juga menolak nilai di luar batas', () async {
      for (final c in [
        WalletsCompanion.insert(
            name: 'X', kind: WalletKind.paylater, creditLimit: const Value(0)),
        WalletsCompanion.insert(
            name: 'X', kind: WalletKind.paylater, dueDay: const Value(29)),
      ]) {
        await expectLater(
            db.into(db.wallets).insert(c), throwsA(isA<SqliteException>()));
      }
    });

    test('update: ubah ke jenis lain mengosongkan limit & jatuh tempo',
        () async {
      final id = await wallets.add(
          name: 'GoPayLater',
          kind: WalletKind.paylater,
          creditLimit: 1000000,
          dueDay: 10);
      final w = (await wallets.getById(id))!;

      await wallets.update(w.copyWith(dueDay: const Value(15)));
      expect((await wallets.getById(id))!.dueDay, 15);

      await expectLater(wallets.update(w.copyWith(dueDay: const Value(31))),
          throwsA(isA<InvalidInputException>()));

      await wallets.update(w.copyWith(kind: WalletKind.ewallet));
      final after = (await wallets.getById(id))!;
      expect(after.creditLimit, isNull);
      expect(after.dueDay, isNull);
    });
  });

  group('saldo, utang, uang bebas, sisa limit', () {
    test('getter WalletWithBalance', () async {
      final id = await wallets.add(
          name: 'SPayLater', kind: WalletKind.paylater, creditLimit: 500000);
      await spend(id, 200000);
      var w = await walletOf(id);
      expect(w.isPaylater, isTrue);
      expect(w.balance, -200000);
      expect(w.debt, 200000);
      expect(w.remainingLimit, 300000);
      expect(w.isOverdrawn, isFalse, reason: 'paylater minus bukan "minus"');

      // Utang melebihi limit → sisa limit minimum 0.
      await spend(id, 400000);
      w = await walletOf(id);
      expect(w.debt, 600000);
      expect(w.remainingLimit, 0);

      // Dompet biasa: tidak ada utang/sisa limit, minus = overdrawn.
      await spend(cashId, 1000);
      final cash = await walletOf(cashId);
      expect(cash.isPaylater, isFalse);
      expect(cash.debt, 0);
      expect(cash.remainingLimit, isNull);
      expect(cash.isOverdrawn, isTrue);
    });

    test('paylater bersaldo plus: utang 0, sisa limit = limit', () async {
      final id = await wallets.add(
          name: 'Akulaku',
          kind: WalletKind.paylater,
          initialBalance: 5000,
          creditLimit: 100000);
      final w = await walletOf(id);
      expect(w.debt, 0);
      expect(w.remainingLimit, 100000);
    });

    test('total saldo hanya dompet non-paylater', () async {
      await txs.add(
          type: TxType.income,
          amount: 1000000,
          walletId: bcaId,
          categoryId: gajiId,
          date: day);
      final pl = await wallets.add(
          name: 'SPayLater', kind: WalletKind.paylater, initialBalance: -50000);
      await spend(pl, 150000);
      expect(await wallets.watchTotalBalance().first, 1000000);
    });

    test('ringkasan: utang, uang bebas, sisa limit, arsip diabaikan', () async {
      await txs.add(
          type: TxType.income,
          amount: 800000,
          walletId: bcaId,
          categoryId: gajiId,
          date: day);
      final a = await wallets.add(
          name: 'SPayLater', kind: WalletKind.paylater, creditLimit: 1000000);
      final b = await wallets.add(name: 'Kredivo', kind: WalletKind.paylater);
      final c = await wallets.add(
          name: 'Akulaku', kind: WalletKind.paylater, creditLimit: 300000);
      await spend(a, 250000);
      await spend(b, 100000);
      // Dompet c berlimit tanpa utang; dompet arsip tidak ikut.
      final archived = await wallets.add(
          name: 'Lama', kind: WalletKind.paylater, creditLimit: 999999);
      await spend(archived, 70000);
      await wallets.setArchived(archived, true);

      final s = await wallets.watchBalanceSummary().first;
      expect(s.saldo, 800000);
      expect(s.paylaterDebt, 350000);
      expect(s.freeMoney, 450000);
      expect(s.remainingLimit, 750000 + 300000);
      expect(s.hasPaylater, isTrue);
      expect(c, isPositive);
    });

    test('tanpa paylater: utang 0, sisa limit null, hasPaylater false',
        () async {
      final s = await wallets.watchBalanceSummary().first;
      expect(
          s,
          const BalanceSummary(
              saldo: 0,
              paylaterDebt: 0,
              remainingLimit: null,
              hasPaylater: false));
      expect(s.freeMoney, 0);
    });

    test('paylater tanpa limit: sisa limit null', () async {
      final id = await wallets.add(name: 'Kredivo', kind: WalletKind.paylater);
      await spend(id, 1000);
      final s = await wallets.watchBalanceSummary().first;
      expect(s.remainingLimit, isNull);
      expect(s.paylaterDebt, 1000);
    });
  });

  group('bayar tagihan & statistik', () {
    test('transfer ke paylater diizinkan & mengurangi utang', () async {
      await txs.add(
          type: TxType.income,
          amount: 500000,
          walletId: bcaId,
          categoryId: gajiId,
          date: day);
      final pl = await wallets.add(
          name: 'SPayLater', kind: WalletKind.paylater, creditLimit: 400000);
      await spend(pl, 300000);
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: pl, amount: 120000, date: day);

      final w = await walletOf(pl);
      expect(w.balance, -180000);
      expect(w.debt, 180000);
      expect(w.remainingLimit, 220000);
      expect((await walletOf(bcaId)).balance, 380000);

      final s = await wallets.watchBalanceSummary().first;
      expect(s.saldo, 380000);
      expect(s.paylaterDebt, 180000);
      expect(s.freeMoney, 200000);

      // Lunas.
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: pl, amount: 180000, date: day);
      expect((await walletOf(pl)).debt, 0);
      expect((await wallets.watchBalanceSummary().first).paylaterDebt, 0);
    });

    test('belanja paylater = pengeluaran; bayar tagihan bukan pengeluaran',
        () async {
      final pl =
          await wallets.add(name: 'GoPayLater', kind: WalletKind.paylater);
      await spend(pl, 75000);
      await txs.transfer(
          fromWalletId: cashId, toWalletId: pl, amount: 75000, date: day);

      final month = DateTime(2026, 12);
      final summary = await txs.watchMonthSummary(month).first;
      expect(summary.expense, 75000);
      expect(summary.income, 0);

      final byCat = await txs.watchExpenseByCategory(month).first;
      expect(byCat.single.category.id, makanId);
      expect(byCat.single.total, 75000);

      final stats = await StatsRepository(db).getStats(month, today: day);
      expect(stats.expense, 75000);
    });

    test('budget menghitung belanja paylater, bukan bayar tagihan', () async {
      final budgets = BudgetRepository(db);
      await budgets.setLimit(
          categoryId: makanId, month: '2026-12', limitAmount: 100000);
      final pl = await wallets.add(name: 'Kredivo', kind: WalletKind.paylater);
      await spend(pl, 90000);
      await txs.transfer(
          fromWalletId: bcaId, toWalletId: pl, amount: 90000, date: day);

      final usage =
          await budgets.watchBudgets('2026-12', today: () => day).first;
      expect(usage.single.spent, 90000);
      expect(usage.single.status, BudgetStatus.hatiHati);
    });
  });

  group('provider', () {
    test('balanceSummaryProvider & totalBalanceProvider', () async {
      final container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
      ]);
      addTearDown(container.dispose);
      final subs = [
        container.listen(balanceSummaryProvider, (_, __) {}),
        container.listen(totalBalanceProvider, (_, __) {}),
      ];
      expect(await container.read(totalBalanceProvider.future), 0);

      final pl = await container.read(walletRepositoryProvider).add(
          name: 'SPayLater',
          kind: WalletKind.paylater,
          creditLimit: 100000,
          dueDay: 25);
      await spend(pl, 40000);
      await Future<void>.delayed(Duration.zero);

      final s = await container.read(balanceSummaryProvider.future);
      expect(s.paylaterDebt, 40000);
      expect(s.freeMoney, -40000);
      expect(s.remainingLimit, 60000);
      expect(await container.read(totalBalanceProvider.future), 0);
      for (final sub in subs) {
        sub.close();
      }
    });
  });

  test('template paylater: 4 dompet paylater dengan warna pastel', () {
    expect(paylaterTemplates.map((t) => t.name),
        ['SPayLater', 'GoPayLater', 'Kredivo', 'Akulaku']);
    expect(
        paylaterTemplates.every((t) => t.kind == WalletKind.paylater), isTrue);
    for (final t in paylaterTemplates) {
      expect(t.color, matches(RegExp(r'^#[0-9A-F]{6}$')));
    }
  });

  test('WalletKind.paylater disimpan sebagai index 3 (data lama aman)', () {
    expect(WalletKind.values.map((k) => k.name),
        ['cash', 'bank', 'ewallet', 'paylater']);
  });
}
