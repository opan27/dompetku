// Helper bersama test layar Budget & Target.
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/budget_providers.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/features/budget/budget_controller.dart';
import 'package:dompetku/features/budget/budget_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers.dart';

// ID seed default: Cash 1, BCA 2, GoPay 3, Dana 4; kategori pengeluaran
// Makan 1, Transport 2, Kos 3, Kuota 4, Nongkrong 5, Belanja 6; Gaji 7.
const cashId = 1, bcaId = 2, makanId = 1, transportId = 2, kosId = 3, kuotaId = 4, nongkrongId = 5, gajiId = 7;

/// Bulan [testNow] (8 Des 2026).
const thisMonth = '2026-12';
const lastMonth = '2026-11';

/// Catat pengeluaran [amount] kategori [categoryId] di bulan ini (dari Cash).
Future<void> spend(ProviderContainer c, int categoryId, int amount) => c
    .read(transactionRepositoryProvider)
    .add(type: TxType.expense, amount: amount, walletId: cashId, categoryId: categoryId, date: DateTime(2026, 12, 2));

Future<void> limit(ProviderContainer c, int categoryId, int amount, {String month = thisMonth}) =>
    c.read(budgetRepositoryProvider).setLimit(categoryId: categoryId, month: month, limitAmount: amount);

/// Makan 83% (hati-hati), Transport 70% (aman), Nongkrong jebol Rp 50.000,
/// Kuota tepat 80% (hati-hati).
Future<void> seedBudgets(ProviderContainer c) async {
  await limit(c, makanId, 1400000);
  await spend(c, makanId, 1175000);
  await limit(c, transportId, 600000);
  await spend(c, transportId, 420000);
  await limit(c, nongkrongId, 300000);
  await spend(c, nongkrongId, 350000);
  await limit(c, kuotaId, 200000);
  await spend(c, kuotaId, 160000);
}

/// Pemasukan BCA Rp 2.800.000 (saldo dompet asal tabung).
Future<void> seedIncome(ProviderContainer c) => c
    .read(transactionRepositoryProvider)
    .add(type: TxType.income, amount: 2800000, walletId: bcaId, categoryId: gajiId, date: DateTime(2026, 12, 1));

Future<int> addGoal(ProviderContainer c, String name, int target, {DateTime? deadline}) =>
    c.read(goalRepositoryProvider).add(name: name, target: target, deadline: deadline);

/// Pompa layar Budget & Target (tanpa router) lalu isi data.
Future<ProviderContainer> pumpBudget(
  WidgetTester tester, {
  Future<void> Function(ProviderContainer c)? seed,
  Size size = const Size(390, 844),
}) async {
  final c = await pumpApp(tester, const BudgetScreen(), size: size);
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

/// Pindah ke tab [label] ("Budget"/"Target") di [BrutalTabs].
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(of: find.byType(BrutalTabs<BudgetTab>), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Kolom teks di dalam [BrutalTextField] berlabel [label].
Finder fieldOf(String label) =>
    find.descendant(of: find.widgetWithText(BrutalTextField, label), matching: find.byType(TextField));

/// Tombol [BrutalButton] dengan label aksesibilitas [semantic].
Finder buttonLabeled(String semantic) =>
    find.byWidgetPredicate((w) => w is BrutalButton && (w.semanticLabel ?? w.label) == semantic);

/// Gulir sampai [f] terlihat lalu ketuk.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(f.first);
  await tester.pumpAndSettle();
  await tester.tap(f.first);
  await tester.pumpAndSettle();
}

/// Tombol di dalam sheet yang terbuka.
Finder inSheet(Finder f) => find.descendant(of: find.byType(BrutalSheet), matching: f);

/// Ekspresi Dompi yang tampil di atas tab.
DompiMood dompiMood(WidgetTester tester) => tester.widget<DompiMascot>(find.byType(DompiMascot)).mood;

/// Saldo dompet [id] sekarang.
Future<int> balanceOf(ProviderContainer c, int id) async {
  final all = await c.read(walletRepositoryProvider).watchWallets(includeArchived: true).first;
  return all.firstWhere((w) => w.id == id).balance;
}
