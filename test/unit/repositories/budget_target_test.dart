// T-22: logika Budget & Target (PRD §5, §6.9) — ringkasan budget, salin
// bulan lalu, validasi limit, setoran target (+ Celengan), provider.
import 'package:dompetku/data/budget_providers.dart';
import 'package:dompetku/data/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

const kosId = 3;
const nongkrongId = 5;

void main() {
  late AppDatabase db;
  late BudgetRepository budgets;
  late GoalRepository goals;
  late TransactionRepository txs;
  late WalletRepository wallets;
  late CategoryRepository cats;

  setUp(() {
    db = newTestDb();
    budgets = BudgetRepository(db);
    goals = GoalRepository(db);
    txs = TransactionRepository(db);
    wallets = WalletRepository(db);
    cats = CategoryRepository(db);
  });
  tearDown(() => db.close());

  Future<void> spend(int cat, int amount, DateTime date) =>
      txs.add(type: TxType.expense, amount: amount, walletId: cashId, categoryId: cat, date: date);

  Future<Map<int, int>> balances() async =>
      {for (final w in await wallets.watchWallets(includeArchived: true).first) w.id: w.balance};

  group('Budget: ringkasan bulan', () {
    final today = DateTime(2026, 3, 22, 15); // sisa 22–31 Maret = 10 hari

    test('kategori ber-budget + belum ber-budget, status ambang 80/100, total', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 100000);
      await budgets.setLimit(categoryId: transportId, month: '2026-03', limitAmount: 100000);
      await budgets.setLimit(categoryId: kosId, month: '2026-03', limitAmount: 100000);
      await budgets.setLimit(categoryId: nongkrongId, month: '2026-03', limitAmount: 100000);
      await spend(makanId, 79999, DateTime(2026, 3, 1)); // < 80% → aman
      await spend(transportId, 80000, DateTime(2026, 3, 2)); // 80% → hati-hati
      await spend(kosId, 100000, DateTime(2026, 3, 3)); // 100% → hati-hati
      await spend(nongkrongId, 150000, DateTime(2026, 3, 4)); // > 100% → jebol
      await spend(makanId, 5000, DateTime(2026, 2, 28)); // bulan lain

      final o = await budgets.watchOverview('2026-03', today: () => today).first;
      // Urut kategori (stabil), bukan urut status.
      expect(o.items.map((b) => b.category.id), [makanId, transportId, kosId, nongkrongId]);
      expect(o.items.map((b) => b.status),
          [BudgetStatus.aman, BudgetStatus.hatiHati, BudgetStatus.hatiHati, BudgetStatus.jebol]);
      expect(o.items.map((b) => b.percent), [79, 80, 100, 150]);
      expect(o.items.first.spent, 79999);
      // Sisa per hari = (100.000 − 79.999) ÷ 10 = 2.000 (dibulatkan ke bawah).
      expect(o.items.first.dailyAllowance, 2000);
      expect(o.items[2].dailyAllowance, 0);
      expect(o.items.last.dailyAllowance, 0);
      expect(o.items.last.overspent, 50000);

      // Kategori pengeluaran tanpa budget (Kuota, Belanja); pemasukan tidak ikut.
      expect(o.unbudgeted.map((c) => c.category.name), ['Kuota', 'Belanja', 'Kebutuhan rumah', 'Lainnya']);
      expect(o.unbudgeted.every((c) => c.total == 0), isTrue);

      expect(o.totalLimit, 400000);
      expect(o.totalSpent, 409999);
      expect(o.totalRemaining, -9999);
      expect(o.totalStatus, BudgetStatus.jebol);
      expect(o.hasJebol, isTrue);
      expect(o.jebol.single.category.id, nongkrongId);
      expect(o.worst!.category.id, nongkrongId);
      expect(o.isCurrentMonth, isTrue);
      expect(o.remainingDays, 10);
      expect(o.monthStart, DateTime(2026, 3));
      expect(o.canCopyFromPrevious, isFalse);
    });

    test('bulan kosong: semua kategori pengeluaran belum ber-budget, tanpa jebol', () async {
      await spend(makanId, 12000, DateTime(2026, 3, 5));
      final o = await budgets.watchOverview('2026-03', today: () => today).first;
      expect(o.isEmpty, isTrue);
      expect(o.unbudgeted, hasLength(8));
      expect(o.unbudgeted.first.total, 12000);
      expect(o.totalLimit, 0);
      expect(o.hasJebol, isFalse);
      expect(o.worst, isNull);
    });

    test('bulan lampau: sisa per hari 0, bukan bulan berjalan', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-02', limitAmount: 100000);
      final o = await budgets.watchOverview('2026-02', today: () => today).first;
      expect(o.isCurrentMonth, isFalse);
      expect(o.remainingDays, 0);
      expect(o.items.single.dailyAllowance, 0);
    });

    test('stream ikut update saat transaksi & limit berubah', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 100000);
      final emitted = <BudgetOverview>[];
      final sub = budgets.watchOverview('2026-03', today: () => today).listen(emitted.add);
      await pumpEventQueue();
      expect(emitted.last.hasJebol, isFalse);

      await spend(makanId, 120000, DateTime(2026, 3, 10));
      await pumpEventQueue();
      expect(emitted.last.hasJebol, isTrue);
      expect(emitted.last.items.single.spent, 120000);

      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 200000);
      await pumpEventQueue();
      expect(emitted.last.items.single.status, BudgetStatus.aman);

      await budgets.deleteLimit(categoryId: makanId, month: '2026-03');
      await pumpEventQueue();
      expect(emitted.last.items, isEmpty);
      expect(emitted.last.unbudgeted.first.total, 120000);
      await sub.cancel();
    });
  });

  group('Budget: salin dari bulan lalu', () {
    test('tidak menimpa, mengembalikan jumlah, info bisa disalin ikut berubah', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-02', limitAmount: 100);
      await budgets.setLimit(categoryId: transportId, month: '2026-02', limitAmount: 50);
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 999);

      var o = await budgets.watchOverview('2026-03').first;
      expect(o.copyableFromPrevious, 1); // hanya Transport
      expect(o.canCopyFromPrevious, isTrue);

      expect(await budgets.copyFromPreviousMonth('2026-03'), 1);
      o = await budgets.watchOverview('2026-03').first;
      expect({for (final b in o.items) b.category.id: b.limit}, {makanId: 999, transportId: 50});
      expect(o.canCopyFromPrevious, isFalse);

      // Diulang: tidak ada yang tersalin lagi.
      expect(await budgets.copyFromPreviousMonth('2026-03'), 0);
    });

    test('bulan lalu kosong → 0, tidak ada yang berubah', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 999);
      expect((await budgets.watchOverview('2026-03').first).canCopyFromPrevious, isFalse);
      expect(await budgets.copyFromPreviousMonth('2026-03'), 0);
      expect((await budgets.watchOverview('2026-03').first).items.single.limit, 999);
    });

    test('Januari menyalin dari Desember; kategori yang kini pemasukan dilewati', () async {
      await budgets.setLimit(categoryId: makanId, month: '2025-12', limitAmount: 7);
      await budgets.setLimit(categoryId: transportId, month: '2025-12', limitAmount: 8);
      final t = (await cats.getById(transportId))!;
      await cats.update(t.copyWith(type: TxType.income));

      expect((await budgets.watchOverview('2026-01').first).copyableFromPrevious, 1);
      expect(await budgets.copyFromPreviousMonth('2026-01'), 1);
      final list = await budgets.watchBudgets('2026-01').first;
      expect(list.single.category.id, makanId);
    });
  });

  group('Budget: validasi limit', () {
    Matcher error(String msg) => throwsA(isA<InvalidInputException>().having((e) => e.message, 'message', msg));

    test('limit ≤ 0, kategori pemasukan, kategori hilang, bulan salah ditolak', () async {
      await expectLater(budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 0),
          error('Limit budget-nya masih nol, isi dulu ya.'));
      await expectLater(budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: -5),
          error('Limit budget-nya masih nol, isi dulu ya.'));
      await expectLater(budgets.setLimit(categoryId: gajiId, month: '2026-03', limitAmount: 100),
          error('"Gaji" itu kategori pemasukan, budget cuma buat kategori pengeluaran ya.'));
      await expectLater(budgets.setLimit(categoryId: 999, month: '2026-03', limitAmount: 100),
          error('Kategorinya sudah nggak ada, pilih yang lain ya.'));
      for (final bad in ['2026-13', '2026-3', 'Maret', '2026-00']) {
        await expectLater(budgets.setLimit(categoryId: makanId, month: bad, limitAmount: 100),
            error('Bulannya nggak valid, coba lagi ya.'));
      }
      expect(await db.select(db.budgets).get(), isEmpty);
    });

    test('limit valid disimpan & ditimpa; hapus limit per kategori', () async {
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 1500000);
      await budgets.setLimit(categoryId: makanId, month: '2026-03', limitAmount: 1400000);
      expect((await budgets.watchBudgets('2026-03').first).single.limit, 1400000);
      await budgets.deleteLimit(categoryId: makanId, month: '2026-03');
      await budgets.deleteLimit(categoryId: makanId, month: '2026-03'); // aman diulang
      expect(await budgets.watchBudgets('2026-03').first, isEmpty);
    });
  });

  group('Target: setoran & Celengan', () {
    late int goalId;
    setUp(() async {
      goalId = await goals.add(name: 'HP baru', target: 5000000);
      await txs.add(
          type: TxType.income, amount: 3000000, walletId: cashId, categoryId: gajiId, date: DateTime(2026, 3, 1));
    });

    test('setoran tanpa potong saldo: tidak ada transfer, Celengan tidak dibuat', () async {
      final before = await balances();
      await goals.addDeposit(goalId, 200000);
      expect((await goals.watchGoal(goalId).first)!.saved, 200000);
      expect(await balances(), before);
      expect(await db.select(db.transactions).get(), hasLength(1)); // hanya pemasukan
      final views = await goals.watchDepositViews(goalId).first;
      expect(views.single.cutsBalance, isFalse);
    });

    test('setoran potong saldo: dompet asal berkurang, Celengan bertambah, total tetap', () async {
      final totalBefore = await wallets.watchTotalBalance().first;
      final depId = await goals.addDeposit(goalId, 500000, fromWalletId: cashId, date: DateTime(2026, 3, 5, 10));

      final celengan = await goals.ensureCelenganWallet();
      expect(celengan.name, 'Celengan');
      expect(celengan.archived, isFalse);
      final b = await balances();
      expect(b[cashId], 2500000);
      expect(b[celengan.id], 500000);
      expect(await wallets.watchTotalBalance().first, totalBefore);
      expect((await goals.watchGoal(goalId).first)!.saved, 500000);

      final transfer = (await db.select(db.transactions).get()).last;
      expect(transfer.type, TxType.transfer);
      expect(transfer.walletId, cashId);
      expect(transfer.toWalletId, celengan.id);
      expect(transfer.amount, 500000);
      expect(transfer.note, 'Tabung: HP baru');
      expect(transfer.date, DateTime(2026, 3, 5, 10));

      final view = (await goals.watchDepositViews(goalId).first).single;
      expect(view.id, depId);
      expect(view.cutsBalance, isTrue);
      expect(view.transfer!.id, transfer.id);
      expect(view.fromWallet!.id, cashId);

      // Setoran kedua memakai Celengan yang sama.
      await goals.addDeposit(goalId, 100000, fromWalletId: bcaId);
      final celenganCount = (await db.select(db.wallets).get()).where((w) => w.name == 'Celengan').length;
      expect(celenganCount, 1);
      expect((await balances())[celengan.id], 600000);
      expect(await wallets.watchTotalBalance().first, totalBefore);
    });

    test('hapus setoran ber-transfer: transfer ikut terhapus, saldo kembali', () async {
      final before = await balances();
      final depId = await goals.addDeposit(goalId, 400000, fromWalletId: cashId);
      final keep = await goals.addDeposit(goalId, 100000);

      expect(await goals.deleteDeposit(depId), isTrue);
      final after = await balances();
      expect(after[cashId], before[cashId]);
      expect(after.values.fold<int>(0, (s, v) => s + v), before.values.fold<int>(0, (s, v) => s + v));
      expect((await goals.watchGoal(goalId).first)!.saved, 100000);
      expect(await db.select(db.transactions).get(), hasLength(1));
      expect(await SettingsRepository(db).getString(SettingKeys.goalDepositTx(depId)), isNull);

      expect(await goals.deleteDeposit(keep), isFalse);
      expect(await goals.deleteDeposit(9999), isFalse); // tidak ada → diam
      expect((await goals.watchGoal(goalId).first)!.saved, 0);
    });

    test('transfer sudah dihapus dari Riwayat: hapus setoran tetap jalan', () async {
      final depId = await goals.addDeposit(goalId, 300000, fromWalletId: cashId);
      final view = (await goals.watchDepositViews(goalId).first).single;
      await txs.delete(view.transfer!.id);
      expect((await goals.watchDepositViews(goalId).first).single.cutsBalance, isFalse);

      expect(await goals.deleteDeposit(depId), isFalse);
      expect((await goals.watchGoal(goalId).first)!.saved, 0);
      expect(await db.select(db.goalDeposits).get(), isEmpty);
    });

    test('hapus target: setoran hilang, transfer ke Celengan tetap (saldo tidak berubah)', () async {
      await goals.addDeposit(goalId, 300000, fromWalletId: cashId);
      final before = await balances();
      await goals.delete(goalId);
      expect(await balances(), before);
      expect(await db.select(db.goalDeposits).get(), isEmpty);
      final keys = (await db.select(db.settings).get()).map((s) => s.key);
      expect(keys.where((k) => k.startsWith(SettingKeys.goalDepositTxPrefix)), isEmpty);
    });

    test('validasi: nominal ≤ 0, target hilang, dari Celengan, dompet arsip → tidak ada yang tersimpan', () async {
      await expectLater(goals.addDeposit(goalId, 0), throwsA(isA<InvalidInputException>()));
      await expectLater(goals.addDeposit(goalId, -1, fromWalletId: cashId), throwsA(isA<InvalidInputException>()));
      await expectLater(goals.addDeposit(999, 1000), throwsA(isA<InvalidInputException>()));

      // Dompet arsip ditolak; pembuatan Celengan ikut di-rollback.
      await wallets.setArchived(bcaId, true);
      await expectLater(goals.addDeposit(goalId, 1000, fromWalletId: bcaId), throwsA(isA<TxValidationException>()));
      expect((await db.select(db.wallets).get()).where((w) => w.name == 'Celengan'), isEmpty);
      expect(await SettingsRepository(db).getInt(SettingKeys.celenganWalletId), isNull);

      final celengan = await goals.ensureCelenganWallet();
      await expectLater(
          goals.addDeposit(goalId, 1000, fromWalletId: celengan.id),
          throwsA(isA<InvalidInputException>()
              .having((e) => e.message, 'message', 'Uangnya sudah di Celengan, pilih dompet lain ya.')));

      expect(await db.select(db.goalDeposits).get(), isEmpty);
      expect((await goals.watchGoal(goalId).first)!.saved, 0);
      expect(await db.select(db.transactions).get(), hasLength(1));
    });

    test('Celengan: pakai dompet bernama "celengan" yang ada, buka lagi jika diarsipkan', () async {
      final existing = await wallets.add(name: 'celengan', kind: WalletKind.cash);
      await wallets.setArchived(existing, true);
      final w = await goals.ensureCelenganWallet();
      expect(w.id, existing);
      expect(w.archived, isFalse);
      expect((await wallets.getById(existing))!.archived, isFalse);
      expect(await SettingsRepository(db).getInt(SettingKeys.celenganWalletId), existing);

      // Diarsipkan lagi → setoran berikutnya membukanya kembali.
      await wallets.setArchived(existing, true);
      await goals.addDeposit(goalId, 1000, fromWalletId: cashId);
      expect((await wallets.getById(existing))!.archived, isFalse);
    });
  });

  group('Target: persen, selesai, tenggat', () {
    test('persen tampil maks 100 tapi nilai asli disimpan; selesai ≥ 100%', () async {
      final id = await goals.add(name: 'Sepatu', target: 400000);
      await goals.addDeposit(id, 399999);
      var g = (await goals.watchGoal(id).first)!;
      expect(g.percent, 99);
      expect(g.isCompleted, isFalse);

      await goals.addDeposit(id, 1);
      g = (await goals.watchGoal(id).first)!;
      expect(g.percent, 100);
      expect(g.isCompleted, isTrue);

      await goals.addDeposit(id, 100000);
      g = (await goals.watchGoal(id).first)!;
      expect(g.saved, 500000);
      expect(g.rawPercent, 125);
      expect(g.percent, 100);
      expect(g.progress, 1.0);
      expect(g.remaining, 0);
    });

    test('sisa hari tenggat per hari lokal', () async {
      final today = DateTime(2026, 12, 10, 23, 59);
      final id = await goals.add(name: 'Liburan', target: 1000, deadline: DateTime(2027, 3, 1));
      final g = (await goals.watchGoal(id).first)!;
      expect(g.daysLeft(today), 81);
      expect(g.daysLeft(DateTime(2027, 3, 1, 8)), 0);
      expect(g.daysLeft(DateTime(2027, 3, 3)), -2);
      expect(g.isOverdue(DateTime(2027, 3, 3)), isTrue);
      expect(g.isOverdue(DateTime(2027, 3, 1)), isFalse);
      // "Hari ini" dalam UTC tetap dihitung per hari lokal.
      expect(g.daysLeft(DateTime(2027, 3, 1, 12).toUtc()), 0);

      final noDeadline = (await goals.watchGoal(await goals.add(name: 'X', target: 1)).first)!;
      expect(noDeadline.daysLeft(today), isNull);
      expect(noDeadline.isOverdue(today), isFalse);
    });
  });

  group('Provider Budget & Target', () {
    late ProviderContainer container;
    setUp(() async {
      // Periode = bulan kalender (tanggal tetap 1); mode gaji dites di
      // budget_period_providers_test.
      await SettingsRepository(db).setBudgetPeriodSettings(BudgetPeriodSettings.calendar);
      container = ProviderContainer(overrides: [
        dbProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 3, 22, 9)),
      ]);
    });
    tearDown(() => container.dispose());

    test('budgetOverviewProvider & currentBudgetOverviewProvider realtime', () async {
      final subs = [
        container.listen(budgetOverviewProvider(DateTime(2026, 3, 15)), (_, __) {}),
        container.listen(currentBudgetOverviewProvider, (_, __) {}),
      ];
      await container.read(currentBudgetOverviewProvider.future);
      await container
          .read(budgetRepositoryProvider)
          .setLimit(categoryId: makanId, month: '2026-03', limitAmount: 100000);
      await spend(makanId, 120000, DateTime(2026, 3, 20));
      await pumpEventQueue();

      for (final p in [budgetOverviewProvider(DateTime(2026, 3, 15)), currentBudgetOverviewProvider]) {
        final o = container.read(p).value!;
        expect(o.month, '2026-03');
        expect(o.hasJebol, isTrue);
        expect(o.jebol.single.overspent, 20000);
        expect(o.remainingDays, 10);
      }
      for (final s in subs) {
        s.close();
      }
    });

    test('provider family budget/target autoDispose saat tak ditonton lagi', () async {
      final march = DateTime(2026, 3);
      final subs = [
        container.listen(budgetOverviewProvider(march), (_, __) {}),
        container.listen(goalProvider(1), (_, __) {}),
        container.listen(goalDepositViewsProvider(1), (_, __) {}),
      ];
      await container.read(budgetOverviewProvider(march).future);
      expect(container.exists(budgetOverviewProvider(march)), isTrue);
      for (final s in subs) {
        s.close();
      }
      await pumpEventQueue();
      expect(container.exists(budgetOverviewProvider(march)), isFalse);
      expect(container.exists(goalProvider(1)), isFalse);
      expect(container.exists(goalDepositViewsProvider(1)), isFalse);
    });

    test('goalsOverviewProvider, setoran via provider, dompet asal tanpa Celengan', () async {
      final subs = [
        container.listen(goalsOverviewProvider, (_, __) {}),
        container.listen(depositSourceWalletsProvider, (_, __) {}),
      ];
      final repo = container.read(goalRepositoryProvider);
      final a = await repo.add(name: 'HP baru', target: 1000);
      await repo.add(name: 'Laptop', target: 1000);
      await container.read(goalsOverviewProvider.future);
      await pumpEventQueue();
      expect(container.read(goalsOverviewProvider).value!.anyCompleted, isFalse);

      await repo.addDeposit(a, 1000, fromWalletId: cashId);
      await pumpEventQueue();
      final o = container.read(goalsOverviewProvider).value!;
      expect(o.anyCompleted, isTrue);
      expect(o.completed.single.name, 'HP baru');
      expect(o.closest!.name, 'Laptop');
      expect(o.totalSaved, 1000);
      expect(o.today, DateTime(2026, 3, 22));

      final celengan = await repo.ensureCelenganWallet();
      final sources = container.read(depositSourceWalletsProvider).value!;
      expect(sources.map((w) => w.id), isNot(contains(celengan.id)));
      expect(sources.map((w) => w.id), contains(cashId));
      for (final s in subs) {
        s.close();
      }
    });
  });
}
