// Label periode di kartu Budget (T-37 UI): "Periode … · sisa N hari", tanda
// "±" untuk akhir perkiraan, dan sisa per hari mengikuti mode periode.
import 'package:dompetku/data/budget_providers.dart';
import 'package:dompetku/data/database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'budget_test_utils.dart';

String _label(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('budget-period'))).data!;

Future<void> _mode(ProviderContainer c, BudgetPeriodSettings s) =>
    c.read(settingsRepositoryProvider).setBudgetPeriodSettings(s);

void main() {
  testWidgets('gajian 28 Nov: periode 28 Nov – ±30 Des', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      await c.read(transactionRepositoryProvider).add(
          type: TxType.income, amount: 5000000, walletId: bcaId, categoryId: gajiId, date: DateTime(2026, 11, 28));
      await limit(c, makanId, 230000);
      await spend(c, makanId, 7000);
    });
    expect(find.text('Desember'), findsOneWidget);
    expect(_label(tester), 'Periode 28 Nov – ±30 Des · sisa 23 hari');
    // (230.000 − 7.000) / 23 = 9.695.
    expect(find.text('Jatah Rp 9.695 per hari'), findsOneWidget);
  });

  testWidgets('bulan kalender: tanpa "±", sisa 24 hari (8–31 Des)', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      await _mode(c, BudgetPeriodSettings.calendar);
      await seedBudgets(c);
    });
    expect(_label(tester), 'Periode 1 Des – 31 Des · sisa 24 hari');
    // (1.400.000 − 1.175.000) / 24 = 9.375.
    expect(find.text('Jatah Rp 9.375 per hari'), findsOneWidget);
  });

  testWidgets('tanggal tetap 25: periode 25 Nov – 24 Des, sisa 17 hari', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      await _mode(c, const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));
      await limit(c, makanId, 170000);
    });
    expect(_label(tester), 'Periode 25 Nov – 24 Des · sisa 17 hari');
    expect(find.text('Jatah Rp 10.000 per hari'), findsOneWidget);
  });
}
