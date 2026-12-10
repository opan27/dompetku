// Periode budget di lapisan data (T-37): setting, tanggal gaji dari DB,
// provider periode berjalan, dan pemakaiannya di Budget, Beranda, Statistik.
import 'package:dompetku/data/budget_providers.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/stats_providers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late ProviderContainer container;

  setUp(() {
    db = newTestDb();
    now = DateTime(2026, 12, 10, 9);
    container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => now),
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> advanceTo(DateTime t) async {
    now = t;
    container.read(todayProvider.notifier).refresh();
    await pumpEventQueue();
  }

  Future<int> add(TxType type, int amount, DateTime date, {int categoryId = makanId}) =>
      container.read(transactionRepositoryProvider).add(
            type: type,
            amount: amount,
            walletId: cashId,
            categoryId: categoryId,
            date: date,
          );
  Future<int> gaji(DateTime date, [int amount = 5000000]) => add(TxType.income, amount, date, categoryId: gajiId);
  Future<int> spend(int amount, DateTime date, {int categoryId = makanId}) =>
      add(TxType.expense, amount, date, categoryId: categoryId);

  SettingsRepository settings() => container.read(settingsRepositoryProvider);

  group('Setting periode', () {
    test('default gaji + tgl 1; simpan mode & tanggal; realtime', () async {
      final s = settings();
      expect(await s.getBudgetPeriodSettings(), BudgetPeriodSettings.defaults);
      final seen = <BudgetPeriodSettings>[];
      final sub = s.watchBudgetPeriodSettings().listen(seen.add);
      await pumpEventQueue();

      await s.setBudgetPeriodMode(BudgetPeriodMode.fixedDay);
      await pumpEventQueue();
      await s.setBudgetPeriodDay(25);
      await pumpEventQueue();
      expect(await s.getBudgetPeriodSettings(), const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));
      expect(seen.last, const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));

      await s.setBudgetPeriodSettings(const BudgetPeriodSettings(mode: BudgetPeriodMode.lastWorkday, day: 3));
      expect(await s.getString(SettingKeys.budgetPeriodMode), 'lastWorkday');
      expect(await s.getInt(SettingKeys.budgetPeriodDay), 3);
      await sub.cancel();
    });

    test('tanggal di luar 1–28 ditolak; nilai rusak → default', () async {
      final s = settings();
      await expectLater(s.setBudgetPeriodDay(0), throwsA(isA<InvalidInputException>()));
      await expectLater(s.setBudgetPeriodDay(29), throwsA(isA<InvalidInputException>()));
      expect(await s.getString(SettingKeys.budgetPeriodDay), isNull);

      await s.setString(SettingKeys.budgetPeriodMode, 'ngawur');
      await s.setString(SettingKeys.budgetPeriodDay, '99');
      expect(await s.getBudgetPeriodSettings(), const BudgetPeriodSettings(day: 28));
    });
  });

  group('Tanggal gaji', () {
    test('hanya pemasukan berkategori "Gaji" (tanpa beda huruf)', () async {
      final repo = container.read(budgetPeriodRepositoryProvider);
      await gaji(DateTime(2026, 11, 28, 8));
      await add(TxType.income, 100000, DateTime(2026, 11, 26), categoryId: 8); // Lainnya
      final bonus = await container.read(categoryRepositoryProvider).add(name: 'Gaji Bonus', type: TxType.income, icon: 'x', color: '#FFF');
      await add(TxType.income, 100000, DateTime(2026, 11, 25), categoryId: bonus);
      await spend(50000, DateTime(2026, 11, 25));
      expect(await repo.getSalaryDates(), [DateTime(2026, 11, 28, 8)]);

      // Nama diubah huruf besar + spasi tetap dikenali.
      await (db.update(db.categories)..where((c) => c.id.equals(gajiId)))
          .write(const CategoriesCompanion(name: Value(' GAJI ')));
      expect(await repo.getSalaryDates(), hasLength(1));
    });

    test('resolver tidak emit ulang untuk transaksi biasa, emit saat gaji/setting berubah', () async {
      final repo = container.read(budgetPeriodRepositoryProvider);
      final seen = <BudgetPeriod>[];
      final sub = repo.watchCurrentPeriod(DateTime(2026, 12, 10)).listen(seen.add);
      await pumpEventQueue();
      expect(seen, hasLength(1));
      expect(seen.single.start, DateTime(2026, 12, 1));

      await spend(10000, DateTime(2026, 12, 5));
      await pumpEventQueue();
      expect(seen, hasLength(1));

      await gaji(DateTime(2026, 11, 28));
      await pumpEventQueue();
      expect(seen.last.start, DateTime(2026, 11, 28));

      await settings().setBudgetPeriodMode(BudgetPeriodMode.lastWorkday);
      await pumpEventQueue();
      expect(seen.last.start, DateTime(2026, 11, 30));
      expect(seen, hasLength(3));
      await sub.cancel();
    });
  });

  group('Provider periode', () {
    test('currentPeriodProvider ikut gaji, setting, dan hari', () async {
      final sub = container.listen(currentPeriodProvider, (_, __) {});
      var p = await container.read(currentPeriodProvider.future);
      expect(p.start, DateTime(2026, 12, 1)); // cadangan tgl 1
      expect(p.end, DateTime(2026, 12, 30));
      expect(p.endIsEstimate, isTrue);

      await gaji(DateTime(2026, 11, 28));
      await pumpEventQueue();
      p = container.read(currentPeriodProvider).value!;
      expect(p.label, 'Periode 28 Nov – 30 Des');
      expect(p.labelFor(now, markEstimate: true), 'Periode 28 Nov – ±30 Des');
      expect(p.monthKey, '2026-12');

      await settings().setBudgetPeriodSettings(const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));
      await pumpEventQueue();
      expect(container.read(currentPeriodProvider).value!.start, DateTime(2026, 11, 25));
      expect(await container.read(budgetPeriodSettingsProvider.future),
          const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));

      await advanceTo(DateTime(2026, 12, 25, 1));
      expect(container.read(currentPeriodProvider).value!.monthKey, '2027-01');
      sub.close();
    });

    test('pratinjau setting & periode per bulan kunci', () async {
      await gaji(DateTime(2026, 11, 28));
      final preview = await container.read(
          budgetPeriodPreviewProvider(const BudgetPeriodSettings(mode: BudgetPeriodMode.lastWorkday)).future);
      expect(preview.start, DateTime(2026, 11, 30));
      final nov = await container.read(budgetPeriodForMonthProvider(DateTime(2026, 11)).future);
      expect(nov.start, DateTime(2026, 11, 1));
      expect(nov.end, DateTime(2026, 11, 27));
      expect(nov.endIsEstimate, isFalse);
    });
  });

  group('Ringkasan Beranda per periode', () {
    test('masuk/keluar periode berjalan, bukan bulan kalender', () async {
      final sub = container.listen(currentPeriodSummaryProvider, (_, __) {});
      await gaji(DateTime(2026, 11, 28));
      await spend(10000, DateTime(2026, 11, 27)); // periode lalu
      await spend(50000, DateTime(2026, 11, 29));
      await spend(20000, DateTime(2026, 12, 5));
      await pumpEventQueue();
      expect(container.read(currentPeriodSummaryProvider).value, const MonthSummary(income: 5000000, expense: 70000));
      expect(identical(currentMonthSummaryProvider, currentPeriodSummaryProvider), isTrue);
      sub.close();
    });

    test('tgl 1–3 belum gajian: ringkasan periode lama berlanjut; lewat tgl 3 pindah ke cadangan tgl 1', () async {
      now = DateTime(2026, 12, 2, 9);
      await gaji(DateTime(2026, 10, 30));
      await spend(30000, DateTime(2026, 11, 15));
      await spend(5000, DateTime(2026, 12, 1));
      final sub = container.listen(currentPeriodSummaryProvider, (_, __) {});
      expect(await container.read(currentPeriodSummaryProvider.future),
          const MonthSummary(income: 5000000, expense: 35000));
      expect((await container.read(currentPeriodProvider.future)).end, DateTime(2026, 12, 2));

      await advanceTo(DateTime(2026, 12, 4, 9));
      await pumpEventQueue();
      expect(container.read(currentPeriodSummaryProvider).value, const MonthSummary(income: 0, expense: 5000));
      sub.close();
    });
  });

  group('Budget per periode', () {
    test('limit dari bulan kunci, terpakai di rentang periode, sisa hari & jatah per hari', () async {
      final budgets = container.read(budgetRepositoryProvider);
      await gaji(DateTime(2026, 11, 28));
      await budgets.setLimit(categoryId: makanId, month: '2026-12', limitAmount: 300000);
      await budgets.setLimit(categoryId: transportId, month: '2026-11', limitAmount: 50000);
      await spend(40000, DateTime(2026, 11, 27)); // periode Nov, tidak dihitung
      await spend(100000, DateTime(2026, 11, 28));

      final subs = [
        container.listen(currentBudgetOverviewProvider, (_, __) {}),
        container.listen(worstBudgetProvider, (_, __) {}),
        container.listen(budgetsForDateProvider(DateTime(2026, 11, 28, 20)), (_, __) {}),
      ];
      final o = await container.read(currentBudgetOverviewProvider.future);
      expect(o.month, '2026-12');
      expect(o.period!.start, DateTime(2026, 11, 28));
      expect(o.isCurrentPeriod, isTrue);
      expect(o.remainingDays, 21); // 10–30 Des
      final makan = o.items.single;
      expect(makan.spent, 100000);
      expect(makan.remainingDays, 21);
      expect(makan.dailyAllowance, 200000 ~/ 21);
      expect(o.copyableFromPrevious, 1);

      // Transaksi 28 Nov masuk budget periode Des.
      final forDate = await container.read(budgetsForDateProvider(DateTime(2026, 11, 28, 20)).future);
      expect(forDate.single.budget.month, '2026-12');

      // Jebol → kartu peringatan.
      await spend(250000, DateTime(2026, 12, 9));
      await pumpEventQueue();
      expect(container.read(worstBudgetProvider).value?.status, BudgetStatus.jebol);
      expect(container.read(currentBudgetOverviewProvider).value!.items.single.dailyAllowance, 0);

      // Salin dari periode sebelumnya.
      final period = await container.read(currentPeriodProvider.future);
      expect(await budgets.copyFromPreviousPeriod(period), 1);
      await pumpEventQueue();
      expect(container.read(currentBudgetOverviewProvider).value!.items, hasLength(2));
      for (final s in subs) {
        s.close();
      }
    });

    test('budgetsProvider(kunci) memakai periode berbulan kunci itu', () async {
      await gaji(DateTime(2026, 10, 30));
      await gaji(DateTime(2026, 11, 28));
      await container.read(budgetRepositoryProvider).setLimit(categoryId: makanId, month: '2026-11', limitAmount: 100000);
      await spend(10000, DateTime(2026, 10, 31)); // periode Nov
      await spend(20000, DateTime(2026, 11, 28)); // periode Des
      final sub = container.listen(budgetsProvider('2026-11'), (_, __) {});
      final list = await container.read(budgetsProvider('2026-11').future);
      expect(list.single.spent, 10000);
      expect(list.single.remainingDays, 0); // periode lampau
      expect(list.single.dailyAllowance, 0);
      sub.close();
    });
  });

  group('Statistik per periode', () {
    test('total, pembanding, batang, rentang, navigasi per bulan kunci', () async {
      await gaji(DateTime(2026, 10, 30));
      await gaji(DateTime(2026, 11, 28));
      await spend(10000, DateTime(2026, 11, 27)); // periode Nov
      await spend(100000, DateTime(2026, 11, 28)); // periode Des
      await spend(20000, DateTime(2026, 12, 5), categoryId: transportId);

      final dec = DateTime(2026, 12);
      final subs = [
        container.listen(statsProvider(dec), (_, __) {}),
        container.listen(monthlyExpenseProvider(dec), (_, __) {}),
        container.listen(statsRangeProvider, (_, __) {}),
        container.listen(currentStatsProvider, (_, __) {}),
      ];
      final d = await container.read(statsProvider(dec).future);
      expect(d.month, dec);
      expect(d.period.start, DateTime(2026, 11, 28));
      expect(d.expense, 120000);
      expect(d.previousExpense, 10000);
      expect(d.bars.map((b) => b.expense), [0, 0, 0, 0, 10000, 120000]);
      expect(d.bars.last.period!.start, DateTime(2026, 11, 28));
      expect(d.bars[4].period!.start, DateTime(2026, 10, 30));
      expect(d.categories.first.total, 100000);
      expect(d.insight.sharpestRise?.category.id, makanId);

      final bars = await container.read(monthlyExpenseProvider(dec).future);
      expect(bars.last.expense, 120000);
      expect((await container.read(currentStatsProvider.future)).expense, 120000);

      // Transaksi paling awal 27 Nov = periode kunci Nov.
      final range = await container.read(statsRangeProvider.future);
      expect(range.first, DateTime(2026, 11));
      expect(range.last, DateTime(2026, 12));

      final nov = await container.read(statsProvider(DateTime(2026, 11)).future);
      expect(nov.expense, 10000);
      expect(nov.period.labelFor(now), 'Periode 30 Okt – 27 Nov');
      for (final s in subs) {
        s.close();
      }
    });
  });
}
