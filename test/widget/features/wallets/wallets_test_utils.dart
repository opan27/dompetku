// Helper bersama test layar Dompet.
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/wallets/wallets_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../helpers.dart';

// ID seed default: Cash 1, BCA 2, GoPay 3, Dana 4 (saldo awal 0); kategori Gaji 7, Makan 1.
const cashId = 1, bcaId = 2, gopayId = 3, danaId = 4, gajiId = 7, makanId = 1;

/// BCA 2.800.000 (gaji), GoPay 650.000 (saldo awal 700.000 − makan 50.000).
/// Total = 3.450.000; Cash & Dana tanpa transaksi.
Future<void> seedWallets(ProviderContainer c) async {
  final tx = c.read(transactionRepositoryProvider);
  await tx.add(type: TxType.income, amount: 2800000, walletId: bcaId, categoryId: gajiId, date: DateTime(2026, 12, 1));
  final gopay = await c.read(walletRepositoryProvider).getById(gopayId);
  await c.read(walletRepositoryProvider).update(gopay!.copyWith(initialBalance: 700000));
  await tx.add(type: TxType.expense, amount: 50000, walletId: gopayId, categoryId: makanId, date: DateTime(2026, 12, 2));
}

/// Pompa layar Dompet (tanpa router) lalu isi data.
Future<ProviderContainer> pumpWallets(
  WidgetTester tester, {
  Future<void> Function(ProviderContainer c)? seed,
  Size size = const Size(390, 844),
}) async {
  final c = await pumpApp(tester, const WalletsScreen(), size: size);
  if (seed != null) await seed(c);
  await tester.pumpAndSettle();
  return c;
}

/// Pompa layar Dompet di router uji: /add & /history diganti layar stub yang
/// menampilkan URL lengkapnya, jadi kontrak query bisa dicek.
Future<GoRouter> pumpWalletsRouted(WidgetTester tester, {Future<void> Function(ProviderContainer c)? seed}) async {
  await initializeDateFormatting('id');
  useDesignSize(tester);
  reduceMotion(tester);
  final router = GoRouter(initialLocation: '/wallets', routes: [
    GoRoute(path: '/wallets', builder: (_, __) => const WalletsScreen()),
    GoRoute(path: '/add', builder: (_, s) => Scaffold(body: Text('URL ${s.uri}'))),
    GoRoute(path: '/history', builder: (_, s) => Scaffold(body: Text('URL ${s.uri}'))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(wrapWithProviders(MaterialApp.router(theme: buildTheme(), routerConfig: router)));
  await tester.pumpAndSettle();
  if (seed != null) {
    await seed(ProviderScope.containerOf(tester.element(find.byType(WalletsScreen))));
    await tester.pumpAndSettle();
  }
  return router;
}

/// Kolom teks di dalam [BrutalTextField] berlabel [label].
Finder fieldOf(String label) =>
    find.descendant(of: find.widgetWithText(BrutalTextField, label), matching: find.byType(TextField));

/// Gulir sampai [f] terlihat lalu ketuk.
Future<void> tapVisible(WidgetTester tester, Finder f) async {
  // ListView membangun item secara malas: gulir layar dulu kalau belum dibangun.
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Semua dompet di DB (termasuk arsip).
Future<List<Wallet>> allWallets(ProviderContainer c) async =>
    (await c.read(walletRepositoryProvider).watchWallets(includeArchived: true).first).map((w) => w.wallet).toList();

/// Teks yang memuat nominal rupiah asli (bukan samaran).
Iterable<String> visibleAmounts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .where((s) => RegExp(r'Rp \d').hasMatch(s));
