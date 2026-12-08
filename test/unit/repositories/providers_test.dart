import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_db.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = newTestDb();
    container = ProviderContainer(overrides: [
      dbProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => DateTime(2026, 3, 10, 9)),
    ]);
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('provider membaca dari repository & ikut berubah setelah aksi',
      () async {
    // Jaga provider tetap hidup selama test.
    final subs = [
      container.listen(totalBalanceProvider, (_, __) {}),
      container.listen(currentMonthSummaryProvider, (_, __) {}),
      container.listen(streakProvider, (_, __) {}),
      container.listen(recentTransactionsProvider(5), (_, __) {}),
    ];

    expect(await container.read(totalBalanceProvider.future), 0);

    await container.read(transactionRepositoryProvider).add(
        type: TxType.income,
        amount: 100000,
        walletId: cashId,
        categoryId: gajiId,
        date: DateTime(2026, 3, 10, 8));
    await pumpEventQueue();

    expect(container.read(totalBalanceProvider).value, 100000);
    expect(container.read(currentMonthSummaryProvider).value,
        const MonthSummary(income: 100000, expense: 0));
    expect(container.read(streakProvider).value, 1);
    expect(container.read(recentTransactionsProvider(5)).value, hasLength(1));

    for (final s in subs) {
      s.close();
    }
  });

  test('provider kompatibilitas lama tetap tersedia', () async {
    expect(await container.read(walletBalancesProvider.future), hasLength(4));
    expect(
        await container.read(expenseCategoriesProvider.future), hasLength(6));
    expect(await container.read(recentTxProvider.future), isEmpty);
  });

  test('hideBalanceProvider default false', () async {
    expect(await container.read(hideBalanceProvider.future), isFalse);
    await container
        .read(settingsRepositoryProvider)
        .setBool(SettingKeys.hideBalance, true);
    expect(
        await container
            .read(settingsRepositoryProvider)
            .getBool(SettingKeys.hideBalance),
        isTrue);
  });
}
