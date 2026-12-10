import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/budget_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';
import 'budget_test_utils.dart';

BrutalProgress _progressOf(WidgetTester tester, int categoryId) => tester.widget<BrutalProgress>(
    find.descendant(of: find.byKey(ValueKey('budget-$categoryId')), matching: find.byType(BrutalProgress)));

Finder _chipIn(int categoryId, String label) =>
    find.descendant(of: find.byKey(ValueKey('budget-$categoryId')), matching: find.widgetWithText(BrutalChip, label));

void main() {
  testWidgets('status & chip sesuai ambang: AMAN / % / JEBOL', (tester) async {
    await pumpBudget(tester, seed: seedBudgets);
    expect(tester.takeException(), isNull);
    expect(find.text('Desember'), findsOneWidget);
    // Mode gaji (default) tanpa Gaji tercatat: mulai 1 Des (cadangan), akhir
    // perkiraan = sehari sebelum hari kerja terakhir Des (Kamis 31) → 30 Des.
    expect(find.text('Periode 1 Des – ±30 Des · sisa 23 hari'), findsOneWidget);

    expect(_chipIn(makanId, '83%'), findsOneWidget);
    expect(_progressOf(tester, makanId).tone, BrutalProgressTone.warning);
    expect(find.text('Rp 1.175.000 dari Rp 1.400.000'), findsOneWidget);
    // (1.400.000 − 1.175.000) / 23 hari (8–30 Des) = 9.782.
    expect(find.text('Jatah Rp 9.782 per hari'), findsOneWidget);

    expect(_chipIn(transportId, 'AMAN'), findsOneWidget);
    expect(_progressOf(tester, transportId).tone, BrutalProgressTone.safe);

    expect(_chipIn(kuotaId, '80%'), findsOneWidget, reason: 'tepat 80% = hati-hati');
    expect(_progressOf(tester, kuotaId).tone, BrutalProgressTone.warning);

    expect(_chipIn(nongkrongId, 'JEBOL'), findsOneWidget);
    expect(_progressOf(tester, nongkrongId).tone, BrutalProgressTone.danger);
    expect(find.text('Kelebihan Rp 50.000 dari limit'), findsOneWidget);
  });

  testWidgets('ada yang jebol: Dompi panik + balon', (tester) async {
    await pumpBudget(tester, seed: seedBudgets);
    expect(dompiMood(tester), DompiMood.panic);
    expect(find.text('Waduh! Budget nongkrong udah jebol Rp 50.000.'), findsOneWidget);
  });

  testWidgets('tidak ada yang jebol: Dompi tidak panik', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      await limit(c, makanId, 1000000);
      await spend(c, makanId, 100000);
    });
    expect(dompiMood(tester), DompiMood.happy);
    expect(find.textContaining('Semua budget aman'), findsOneWidget);
  });

  testWidgets('kosong: ramah, semua kategori pengeluaran menunggu diatur', (tester) async {
    await pumpBudget(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada budget periode ini. Atur limit biar jajan nggak kebablasan!'), findsOneWidget);
    expect(find.text('Belum ada limit'), findsOneWidget);
    for (final name in ['Makan', 'Transport', 'Kos', 'Kuota', 'Nongkrong', 'Belanja']) {
      expect(buttonLabeled('Atur limit $name'), findsOneWidget);
    }
    expect(find.textContaining('Salin dari periode lalu'), findsNothing);
    expect(find.text('Gaji'), findsNothing, reason: 'kategori pemasukan tidak ikut');
  });

  testWidgets('atur limit: validasi tampil, lalu tersimpan', (tester) async {
    final c = await pumpBudget(tester);
    await tapVisible(tester, buttonLabeled('Atur limit Makan'));
    expect(find.text('Limit Makan'), findsOneWidget);
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.text('Limit budget-nya masih nol, isi dulu ya.'), findsOneWidget);
    expect(find.byType(BrutalSheet), findsOneWidget);

    await tester.enterText(fieldOf('Limit sebulan'), '500000');
    await tester.pump();
    expect(find.text('Jadi Rp 500.000'), findsOneWidget);
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.text('Limit Makan jadi Rp 500.000 sebulan.'), findsOneWidget);
    expect(find.text('Rp 0 dari Rp 500.000'), findsOneWidget);
    final o = await c.read(budgetRepositoryProvider).watchOverview(thisMonth, today: () => testNow).first;
    expect(o.items.single.limit, 500000);
  });

  testWidgets('tombol + : wajib pilih kategori dulu', (tester) async {
    await pumpBudget(tester);
    await tester.tap(find.byTooltip('Atur limit baru'));
    await tester.pumpAndSettle();
    expect(find.text('Atur limit baru'), findsWidgets);
    await tester.enterText(fieldOf('Limit sebulan'), '250000');
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.text('Pilih kategorinya dulu ya.'), findsOneWidget);
    await tester.tap(inSheet(find.text('Kos')));
    await tester.pumpAndSettle();
    await tester.tap(inSheet(find.text('Simpan')));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsNothing);
    expect(find.byKey(const ValueKey('budget-$kosId')), findsOneWidget);
  });

  testWidgets('ubah & hapus limit lewat ketuk baris', (tester) async {
    final c = await pumpBudget(tester, seed: (c) => limit(c, makanId, 800000));
    await tapVisible(tester, find.byKey(const ValueKey('budget-$makanId')));
    expect(find.text('Limit Makan'), findsOneWidget);
    expect(find.text('Jadi Rp 800.000'), findsOneWidget, reason: 'limit lama terisi');
    await tester.tap(inSheet(find.text('Hapus limit')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus limit Makan?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.byType(BrutalSheet), findsOneWidget, reason: 'batal = limit tetap');
    expect(find.byKey(const ValueKey('budget-$makanId')), findsOneWidget);

    await tester.tap(inSheet(find.text('Hapus limit')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, hapus'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('budget-$makanId')), findsNothing);
    expect(find.text('Limit Makan dihapus.'), findsOneWidget);
    final o = await c.read(budgetRepositoryProvider).watchOverview(thisMonth, today: () => testNow).first;
    expect(o.isEmpty, isTrue);
  });

  testWidgets('salin dari periode lalu: hanya muncul kalau bisa', (tester) async {
    await pumpBudget(tester, seed: (c) async {
      await limit(c, makanId, 1000000, month: lastMonth);
      await limit(c, transportId, 400000, month: lastMonth);
    });
    final copy = find.text('Salin dari periode lalu (2)');
    expect(copy, findsOneWidget);
    await tapVisible(tester, copy);
    expect(find.text('2 budget periode lalu disalin.'), findsOneWidget);
    expect(find.byKey(const ValueKey('budget-$makanId')), findsOneWidget);
    expect(find.text('Rp 0 dari Rp 400.000'), findsOneWidget);
    expect(find.textContaining('Salin dari periode lalu'), findsNothing);
  });

  testWidgets('salin dari periode lalu: ketuk dua kali cepat = sekali salin, satu snackbar', (tester) async {
    final c = await pumpBudget(tester, seed: (c) async {
      await limit(c, makanId, 1000000, month: lastMonth);
    });
    final copy = find.text('Salin dari periode lalu (1)');
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pump();
    final button = find.widgetWithText(BrutalButton, 'Salin dari periode lalu (1)');
    if (button.evaluate().isNotEmpty) {
      expect(tester.widget<BrutalButton>(button).onPressed, isNull, reason: 'nonaktif selama proses');
      await tester.tap(copy, warnIfMissed: false);
    }
    await tester.pumpAndSettle();
    expect(find.text('1 budget periode lalu disalin.'), findsOneWidget);
    expect(find.text('Nggak ada budget periode lalu yang bisa disalin.'), findsNothing);
    final o = await c.read(budgetRepositoryProvider).watchOverview(thisMonth, today: () => testNow).first;
    expect(o.items, hasLength(1));
  });

  testWidgets('tanpa tombol bersarang & target sentuh ≥ 44', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBudget(tester, seed: seedBudgets);
    expectNoNestedButtons(tester);
    expectMinTouch(tester, find.byTooltip('Atur limit baru'));
    expectMinTouch(tester, find.byKey(const ValueKey('budget-$makanId')));
    await tapVisible(tester, buttonLabeled('Atur limit Kos'));
    expectNoNestedButtons(tester);
    semantics.dispose();
  });
}
