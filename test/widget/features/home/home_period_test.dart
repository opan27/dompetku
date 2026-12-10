// Beranda per periode budget (T-37 UI): label periode di kartu saldo dan
// chip masuk/keluar mengikuti periode, bukan bulan kalender.
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

const _cash = 1, _bca = 2, _makan = 1, _gaji = 7;

Future<void> _expense(ProviderContainer c, int amount, DateTime date) => c
    .read(transactionRepositoryProvider)
    .add(type: TxType.expense, amount: amount, walletId: _cash, categoryId: _makan, date: date);

String _period(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('home-period'))).data!;

void main() {
  testWidgets('tanpa Gaji: periode 1 Des – 30 Des (cadangan tgl 1)', (tester) async {
    await pumpApp(tester, const HomeScreen());
    expect(_period(tester), 'Periode 1 Des – 30 Des');
  });

  testWidgets('gajian 28 Nov: periode mulai 28 Nov, chip masuk/keluar ikut periode', (tester) async {
    final c = await pumpApp(tester, const HomeScreen());
    await c.read(transactionRepositoryProvider).add(
        type: TxType.income, amount: 5000000, walletId: _bca, categoryId: _gaji, date: DateTime(2026, 11, 28, 8));
    await _expense(c, 10000, DateTime(2026, 11, 27, 12)); // periode lalu
    await _expense(c, 20000, DateTime(2026, 11, 28, 12));
    await _expense(c, 25000, DateTime(2026, 12, 8, 9));
    await tester.pumpAndSettle();

    expect(_period(tester), 'Periode 28 Nov – 30 Des');
    expect(find.text('▲ Rp 5.000.000 masuk'), findsOneWidget);
    expect(find.text('▼ Rp 45.000 keluar'), findsOneWidget);
  });

  testWidgets('mode tanggal tetap 25: label & ringkasan pindah', (tester) async {
    final c = await pumpApp(tester, const HomeScreen());
    await c
        .read(settingsRepositoryProvider)
        .setBudgetPeriodSettings(const BudgetPeriodSettings(mode: BudgetPeriodMode.fixedDay, day: 25));
    await _expense(c, 30000, DateTime(2026, 11, 26, 12));
    await tester.pumpAndSettle();
    expect(_period(tester), 'Periode 25 Nov – 24 Des');
    expect(find.text('▼ Rp 30.000 keluar'), findsOneWidget);
  });
}
