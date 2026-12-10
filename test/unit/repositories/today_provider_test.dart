// todayProvider: provider "bulan/hari berjalan" ikut berganti saat lewat
// tengah malam / ganti bulan tanpa perubahan DB.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late ProviderContainer container;

  setUp(() async {
    db = newTestDb();
    // Test ini menguji pergantian bulan kalender: pakai periode tanggal
    // tetap 1 (= bulan kalender). Mode gaji dites di budget_period_providers_test.
    await SettingsRepository(db).setBudgetPeriodSettings(BudgetPeriodSettings.calendar);
    now = DateTime(2026, 3, 31, 23, 0);
    container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => now),
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// Majukan jam lalu panggil refresh() (seperti saat app resume).
  Future<void> advanceTo(DateTime t) async {
    now = t;
    container.read(todayProvider.notifier).refresh();
    await pumpEventQueue();
  }

  test('todayProvider = tanggal lokal tanpa jam', () {
    expect(container.read(todayProvider), DateTime(2026, 3, 31));
  });

  test('refresh() di hari yang sama tidak memicu notifikasi', () async {
    var calls = 0;
    container.listen(todayProvider, (_, __) => calls++);
    await advanceTo(DateTime(2026, 3, 31, 23, 59, 59));
    expect(calls, 0);
    await advanceTo(DateTime(2026, 4, 1, 0, 0));
    expect(calls, 1);
    expect(container.read(todayProvider), DateTime(2026, 4, 1));
  });

  test('lewat tengah malam & ganti bulan: provider current* ikut berubah',
      () async {
    final txs = container.read(transactionRepositoryProvider);
    await txs.add(
        type: TxType.expense,
        amount: 80000,
        walletId: cashId,
        categoryId: makanId,
        date: DateTime(2026, 3, 31, 8));
    await container
        .read(budgetRepositoryProvider)
        .setLimit(categoryId: makanId, month: '2026-03', limitAmount: 100000);

    final subs = [
      container.listen(streakProvider, (_, __) {}),
      container.listen(currentMonthSummaryProvider, (_, __) {}),
      container.listen(currentBudgetsProvider, (_, __) {}),
      container.listen(worstBudgetProvider, (_, __) {}),
      container.listen(currentMonthKeyProvider, (_, __) {}),
    ];
    await pumpEventQueue();

    expect(container.read(streakProvider).value, 1);
    expect(container.read(currentMonthSummaryProvider).value,
        const MonthSummary(income: 0, expense: 80000));
    expect(container.read(currentBudgetsProvider).value, hasLength(1));
    expect(container.read(worstBudgetProvider).value?.status,
        BudgetStatus.hatiHati);
    expect(container.read(currentMonthKeyProvider), '2026-03');

    // 1 April: bulan baru, streak masih dari kemarin.
    await advanceTo(DateTime(2026, 4, 1, 0, 0, 1));
    expect(container.read(currentMonthKeyProvider), '2026-04');
    expect(container.read(streakProvider).value, 1);
    expect(container.read(currentMonthSummaryProvider).value,
        const MonthSummary(income: 0, expense: 0));
    expect(container.read(currentBudgetsProvider).value, isEmpty);
    expect(container.read(worstBudgetProvider).value, isNull);

    // 2 April: streak putus.
    await advanceTo(DateTime(2026, 4, 2, 7));
    expect(container.read(streakProvider).value, 0);

    for (final s in subs) {
      s.close();
    }
  });

  test('budgetsProvider: sisa per hari dihitung ulang tiap hari', () async {
    await container
        .read(budgetRepositoryProvider)
        .setLimit(categoryId: makanId, month: '2026-04', limitAmount: 300000);
    final sub = container.listen(budgetsProvider('2026-04'), (_, __) {});

    await advanceTo(DateTime(2026, 4, 1, 9));
    expect(
        container.read(budgetsProvider('2026-04')).value!.single.dailyAllowance,
        10000); // 300000 / 30 hari
    await advanceTo(DateTime(2026, 4, 21, 9));
    expect(
        container.read(budgetsProvider('2026-04')).value!.single.dailyAllowance,
        30000); // 300000 / 10 hari
    sub.close();
  });

  test('Timer otomatis berganti hari saat lewat 00.00', () async {
    // Jam berjalan nyata mulai 80 ms sebelum tengah malam.
    final sw = Stopwatch()..start();
    final base = DateTime(2026, 3, 31, 23, 59, 59, 920);
    final c = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => base.add(sw.elapsed)),
    ]);
    addTearDown(c.dispose);
    final seen = <DateTime>[];
    c.listen(todayProvider, (_, next) => seen.add(next), fireImmediately: true);
    expect(seen, [DateTime(2026, 3, 31)]);

    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(seen, [DateTime(2026, 3, 31), DateTime(2026, 4, 1)]);
  });
}
