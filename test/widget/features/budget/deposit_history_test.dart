// Riwayat & hapus setoran target (Q2-1) + peringatan saldo minus saat tabung
// potong saldo (Q2-5).
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/budget_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'budget_test_utils.dart';

/// Target HP baru Rp 5jt: setoran Rp 500.000 (1 Des, tanpa potong saldo) dan
/// Rp 1.000.000 (5 Des, potong saldo BCA → Celengan).
Future<void> _seedDeposits(ProviderContainer c) async {
  await seedIncome(c);
  final id = await addGoal(c, 'HP baru', 5000000);
  final repo = c.read(goalRepositoryProvider);
  await repo.addDeposit(id, 500000, date: DateTime(2026, 12, 1, 9));
  await repo.addDeposit(id, 1000000, date: DateTime(2026, 12, 5, 9), fromWalletId: bcaId);
}

Future<int> _celengan(ProviderContainer c) async {
  final all = await c.read(walletRepositoryProvider).watchWallets(includeArchived: true).first;
  return all.firstWhere((w) => w.name == 'Celengan').balance;
}

Future<void> _openEdit(WidgetTester tester) async {
  await openTab(tester, 'Target');
  await tapVisible(tester, buttonLabeled('Ubah target HP baru'));
  expect(find.text('Riwayat setoran'), findsOneWidget);
}

Finder _deleteButton(String label) => find.byTooltip(label);

Future<void> _tapDelete(WidgetTester tester, String label) async {
  await tester.ensureVisible(_deleteButton(label));
  await tester.pumpAndSettle();
  await tester.tap(_deleteButton(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('riwayat: terbaru dulu, tanggal, nominal, "dari BCA" kalau potong saldo', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBudget(tester, seed: _seedDeposits);
    await _openEdit(tester);
    final rows = find.descendant(of: find.byKey(const Key('deposit-history')), matching: find.byType(Text));
    final texts = [for (final e in rows.evaluate()) (e.widget as Text).data];
    expect(texts, ['Rp 1.000.000', '5 Des 2026 · dari BCA', 'Rp 500.000', '1 Des 2026']);
    const cutLabel = 'Hapus setoran Rp 1.000.000 tanggal 5 Des 2026';
    expectMinTouch(tester, _deleteButton(cutLabel));
    expect(find.bySemanticsLabel(cutLabel), findsOneWidget);
    expectNoNestedButtons(tester);
    semantics.dispose();
  });

  testWidgets('riwayat kosong: ajakan nabung', (tester) async {
    await pumpBudget(tester, seed: (c) => addGoal(c, 'HP baru', 5000000));
    await _openEdit(tester);
    expect(find.text('Belum ada setoran. Nabung lewat tombol + Tabung di kartunya ya.'), findsOneWidget);
    expect(find.byKey(const Key('deposit-history')), findsNothing);
  });

  testWidgets('hapus setoran tanpa potong saldo: terkumpul berkurang, saldo tetap', (tester) async {
    final c = await pumpBudget(tester, seed: _seedDeposits);
    await _openEdit(tester);
    await _tapDelete(tester, 'Hapus setoran Rp 500.000 tanggal 1 Des 2026');
    expect(find.text('Hapus setoran Rp 500.000?'), findsOneWidget);
    expect(find.text('Tabungan HP baru berkurang Rp 500.000. Saldo dompet nggak berubah.'), findsOneWidget);
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 500.000'), findsNothing);
    expect(find.text('Rp 1.000.000'), findsOneWidget);
    expect(c.read(goalsOverviewProvider).value!.goals.single.saved, 1000000);
    expect(await balanceOf(c, bcaId), 1800000);
    expect(await _celengan(c), 1000000);
    expect(find.byType(BrutalSheet), findsOneWidget, reason: 'sheet tetap terbuka');
  });

  testWidgets('Q2-12: snackbar hapus setoran tampil DI ATAS sheet Ubah target', (tester) async {
    await pumpBudget(tester, seed: _seedDeposits);
    await _openEdit(tester);
    await _tapDelete(tester, 'Hapus setoran Rp 500.000 tanggal 1 Des 2026');
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    final message = find.text('Setoran Rp 500.000 dihapus.');
    expect(message, findsOneWidget);
    expect(find.byType(BrutalSheet), findsOneWidget);
    // Ketukan di posisi snackbar kena snackbar (paling atas), bukan sheet.
    final hit = tester.hitTestOnBinding(tester.getCenter(message));
    final snack = tester.renderObject(find.byKey(const Key('brutal-snack')));
    expect(hit.path.any((e) => e.target == snack), isTrue, reason: 'snackbar ketutup sheet');
    // Hilang sendiri setelah durasinya.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(message, findsNothing);
  });

  testWidgets('hapus setoran potong saldo: uang balik ke BCA, Celengan berkurang', (tester) async {
    final c = await pumpBudget(tester, seed: _seedDeposits);
    expect(await balanceOf(c, bcaId), 1800000);
    await _openEdit(tester);
    await _tapDelete(tester, 'Hapus setoran Rp 1.000.000 tanggal 5 Des 2026');
    expect(find.textContaining('uangnya balik ke saldo BCA'), findsOneWidget);
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 1.000.000'), findsNothing);
    expect(c.read(goalsOverviewProvider).value!.goals.single.saved, 500000);
    expect(await balanceOf(c, bcaId), 2800000);
    expect(await _celengan(c), 0);
  });

  testWidgets('batal konfirmasi: setoran tetap ada', (tester) async {
    final c = await pumpBudget(tester, seed: _seedDeposits);
    await _openEdit(tester);
    await _tapDelete(tester, 'Hapus setoran Rp 1.000.000 tanggal 5 Des 2026');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Rp 1.000.000'), findsOneWidget);
    expect(c.read(goalsOverviewProvider).value!.goals.single.saved, 1500000);
    expect(await balanceOf(c, bcaId), 1800000);
  });

  group('tabung potong saldo melebihi saldo', () {
    Future<void> openCut(WidgetTester tester, String amount) async {
      await openTab(tester, 'Target');
      await tapVisible(tester, buttonLabeled('Tabung ke HP baru'));
      await tester.enterText(fieldOf('Nominal'), amount);
      await tester.tap(find.bySemanticsLabel('Potong saldo dompet').last);
      await tester.pumpAndSettle();
      await tester.tap(inSheet(find.text('BCA')));
      await tester.pumpAndSettle();
    }

    Future<void> seed(ProviderContainer c) async {
      await seedIncome(c);
      await addGoal(c, 'HP baru', 5000000);
    }

    const warning = 'Saldo BCA cuma Rp 2.800.000, nanti jadi minus.';

    testWidgets('nominal ≤ saldo: tanpa peringatan', (tester) async {
      await pumpBudget(tester, seed: seed);
      await openCut(tester, '2800000');
      expect(find.text(warning), findsNothing);
    });

    testWidgets('peringatan merah + konfirmasi; batal = tidak tersimpan', (tester) async {
      final c = await pumpBudget(tester, seed: seed);
      await openCut(tester, '5000000');
      expect(find.text(warning), findsOneWidget);
      await tester.ensureVisible(inSheet(find.text('Tabung')));
      await tester.tap(inSheet(find.text('Tabung')));
      await tester.pumpAndSettle();
      expect(find.text('Saldo BCA bakal minus'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.byType(BrutalSheet), findsOneWidget);
      expect(await balanceOf(c, bcaId), 2800000);

      await tester.tap(inSheet(find.text('Tabung')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tetap tabung'));
      await tester.pumpAndSettle();
      expect(find.byType(BrutalSheet), findsNothing);
      expect(await balanceOf(c, bcaId), -2200000);
    });
  });
}
