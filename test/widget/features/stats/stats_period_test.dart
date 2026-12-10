// Statistik per periode budget (T-37 UI): label periode di kartu total,
// periode sebelumnya lewat batang, dan default = bulan kunci periode berjalan.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/stats/stats_controller.dart';
import 'package:dompetku/features/stats/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'stats_harness.dart';

const _gaji = 7;

String _text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

Future<void> _salary(ProviderContainer c, DateTime date) => c
    .read(transactionRepositoryProvider)
    .add(type: TxType.income, amount: 5000000, walletId: bca, categoryId: _gaji, date: date);

void main() {
  testWidgets('tanpa Gaji: label periode 1 Des – 30 Des', (tester) async {
    final c = await pumpApp(tester, const StatsScreen());
    await seedSixMonths(c);
    await tester.pumpAndSettle();
    expect(find.text('Keluar Desember'), findsOneWidget);
    expect(_text(tester, 'stats-period'), 'Periode 1 Des – 30 Des');
  });

  testWidgets('gajian 28 Nov: total ikut periode, batang Nov = periode sebelumnya', (tester) async {
    final c = await pumpApp(tester, const StatsScreen());
    await _salary(c, DateTime(2026, 11, 28, 8));
    await addExpense(c, 70000, DateTime(2026, 11, 20));
    await addExpense(c, 100000, DateTime(2026, 11, 28, 12));
    await addExpense(c, 50000, DateTime(2026, 12, 8, 9));
    await tester.pumpAndSettle();
    expect(find.text('Keluar Desember'), findsOneWidget);
    expect(_text(tester, 'stats-period'), 'Periode 28 Nov – 30 Des');
    expect(_text(tester, 'stats-total'), 'Rp 150.000');

    await tester.tap(find.byKey(const ValueKey('stats-bar-2026-11')));
    await tester.pumpAndSettle();
    expect(c.read(statsMonthProvider), DateTime(2026, 11));
    expect(find.text('Keluar November'), findsOneWidget);
    expect(_text(tester, 'stats-period'), 'Periode 1 Nov – 27 Nov');
    expect(_text(tester, 'stats-total'), 'Rp 70.000');
  });

  testWidgets('29 Des setelah gajian 28 Des: default periode kunci Januari', (tester) async {
    final c = await pumpApp(tester, const StatsScreen(), clock: TestClock(DateTime(2026, 12, 29, 10)).call);
    await _salary(c, DateTime(2026, 12, 28, 8));
    await addExpense(c, 40000, DateTime(2026, 12, 29, 9));
    await tester.pumpAndSettle();
    expect(c.read(statsMonthProvider), DateTime(2027, 1));
    expect(find.text('Keluar Januari'), findsOneWidget);
    expect(_text(tester, 'stats-period'), 'Periode 28 Des – 28 Jan');
    expect(_text(tester, 'stats-total'), 'Rp 40.000');
  });
}
