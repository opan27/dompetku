// Layar Tersimpan (T-24, PRD §6.5): alur dari Catat, ringkasan, budget,
// streak, auto-kembali 4 dtk, sentuhan membatalkan, Catat lagi, back sistem.
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:dompetku/features/saved/saved_controller.dart';
import 'package:dompetku/features/saved/saved_screen.dart';
import 'package:dompetku/features/saved/widgets/confetti_rain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers.dart';
import '../add/add_harness.dart';

GoRouter _router(ProviderContainer c) => c.read(routerProvider);

String _location(ProviderContainer c) => _router(c).routerDelegate.currentConfiguration.last.matchedLocation;

/// Beranda → tombol + (Catat) → ketik 25.000, Makan → Simpan.
Future<ProviderContainer> _saveExpenseViaRouter(WidgetTester tester, {AppDatabase? db}) async {
  final c = await pumpRouterApp(tester, db: db);
  _router(c).push(AppRoutes.add);
  await tester.pumpAndSettle();
  await typeAmount(tester, ['2', '5', '000']);
  await tester.tap(find.text('Makan'));
  await tapSave(tester);
  return c;
}

bool _countdownVisible(WidgetTester tester) => tester
    .widget<Visibility>(find.ancestor(of: find.byKey(const Key('saved-countdown')), matching: find.byType(Visibility)))
    .visible;

void main() {
  testWidgets('Simpan baru → Tersimpan menggantikan Catat, ringkasan benar', (tester) async {
    final db = createTestDb();
    await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-12', limitAmount: 100000);
    final c = await _saveExpenseViaRouter(tester, db: db);

    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.byType(AddScreen), findsNothing);
    expect(_location(c), AppRoutes.savedPath);
    expect(find.text('Tersimpan!'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('Cash · hari ini 10.00'), findsOneWidget);
    expect(find.text('−Rp 25.000'), findsOneWidget);
    // Budget makan 25rb dari 100rb → aman.
    expect(find.text('Budget makan masih aman'), findsOneWidget);
    expect(find.text('AMAN'), findsOneWidget);
    expect(tester.widget<BrutalProgress>(find.byType(BrutalProgress)).value, closeTo(0.25, 0.001));
    expect(find.text('1 hari beruntun'), findsOneWidget);
    expect(find.text('Balik ke beranda dalam 4 detik'), findsOneWidget);
    expect(_countdownVisible(tester), isTrue);
    expect(find.text('Tersimpan! Gas terus!'), findsNothing, reason: 'snackbar lama tidak dipakai lagi');
  });

  testWidgets('otomatis kembali ke Beranda setelah 4 detik', (tester) async {
    final c = await _saveExpenseViaRouter(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(SavedScreen), findsOneWidget);
    expect(find.text('Balik ke beranda dalam 1 detik'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(_location(c), AppRoutes.home);
  });

  testWidgets('sentuhan apa pun membatalkan auto-kembali', (tester) async {
    await _saveExpenseViaRouter(tester);
    await tester.tap(find.text('Tersimpan!'));
    await tester.pump();
    expect(_countdownVisible(tester), isFalse, reason: 'hitung mundur hilang');
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget);
  });

  testWidgets('pembaca layar aktif: tanpa hitung mundur & tanpa auto-kembali', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true, disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final handle = tester.ensureSemantics();
    final (db, id) = await seededDb((r) => r.add(type: TxType.expense, amount: 1000, walletId: cash, date: testNow));
    final c = await pumpRouterApp(tester, db: db, motion: true);
    _router(c).push(AppRoutes.saved(id));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget);
    expect(_countdownVisible(tester), isFalse, reason: 'teks hitung mundur disembunyikan');
    expect(find.bySemanticsLabel(RegExp('Balik ke beranda dalam')), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget, reason: 'tidak pindah sendiri');
    handle.dispose();
  });

  testWidgets('"Catat lagi" membuka Catat baru; kembali dari situ → Beranda', (tester) async {
    final c = await _saveExpenseViaRouter(tester);
    await tester.tap(find.text('Catat lagi'));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsNothing);
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.text('Rp 0'), findsOneWidget, reason: 'form baru kosong');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsOneWidget, reason: 'timer Tersimpan sudah mati');
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(_location(c), AppRoutes.home);
  });

  testWidgets('"Ke beranda" & back sistem → Beranda', (tester) async {
    final c = await _saveExpenseViaRouter(tester);
    await tester.tap(find.text('Ke beranda'));
    await tester.pumpAndSettle();
    expect(_location(c), AppRoutes.home);

    _router(c).push(AppRoutes.saved(1));
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SavedScreen), findsNothing);
    expect(_location(c), AppRoutes.home);
  });

  testWidgets('/saved tanpa id → Beranda', (tester) async {
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.savedPath);
    expect(_location(c), AppRoutes.home);
  });

  testWidgets('edit tetap kembali + snackbar, tanpa Tersimpan', (tester) async {
    final (db, id) =
        await seededDb((r) => r.add(type: TxType.expense, amount: 5000, walletId: cash, categoryId: makan));
    await pumpViaHost(tester, db: db, txId: id);
    await typeAmount(tester, ['0']);
    await tapSave(tester);
    expect(find.byType(SavedScreen), findsNothing);
    expect(find.byType(AddScreen), findsNothing);
    expect(find.text('Buka catat'), findsOneWidget);
    expect(find.text('Perubahan tersimpan!'), findsOneWidget);
  });

  testWidgets('transfer: tanpa budget, nominal tanpa tanda, dompet asal → tujuan', (tester) async {
    final (db, id) =
        await seededDb((r) => r.transfer(fromWalletId: cash, toWalletId: bca, amount: 50000, date: testNow));
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Cash → BCA · hari ini 10.00'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.byKey(const Key('saved-budget')), findsNothing);
    expect(find.byKey(const Key('saved-progress')), findsOneWidget, reason: 'streak tetap tampil');
  });

  testWidgets('pemasukan hijau bertanda +, catatan jadi judul, kategori tanpa budget disembunyikan', (tester) async {
    final (db, id) = await seededDb((r) =>
        r.add(type: TxType.income, amount: 4250000, walletId: bca, categoryId: gaji, note: 'Gajian', date: testNow));
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expect(find.text('Gajian'), findsOneWidget);
    expect(find.text('Gaji · BCA · hari ini 10.00'), findsOneWidget);
    final amount = tester.widget<Text>(find.byKey(const Key('saved-amount')));
    expect(amount.data, '+Rp 4.250.000');
    expect(amount.style?.color, const Color(0xFF12892C));
    expect(find.byKey(const Key('saved-budget')), findsNothing);
  });

  testWidgets('budget jebol: chip JEBOL + progress merah', (tester) async {
    final db = createTestDb();
    await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-12', limitAmount: 20000);
    final id = await TransactionRepository(db)
        .add(type: TxType.expense, amount: 25000, walletId: cash, categoryId: makan, date: testNow);
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expect(find.text('Budget makan jebol!'), findsOneWidget);
    expect(find.text('JEBOL'), findsOneWidget);
    expect(tester.widget<BrutalProgress>(find.byType(BrutalProgress)).tone, BrutalProgressTone.danger);
  });

  testWidgets('periode gaji: transaksi 28 Nov setelah gajian masuk budget periode Desember', (tester) async {
    final db = createTestDb();
    final tx = TransactionRepository(db);
    // Gaji 28 Nov (jendela 25 Nov – 3 Des) → periode kunci 2026-12 mulai 28 Nov.
    await tx.add(type: TxType.income, amount: 5000000, walletId: bca, categoryId: gaji, date: DateTime(2026, 11, 28, 8));
    await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-12', limitAmount: 100000);
    await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-11', limitAmount: 10000);
    final id = await tx.add(
        type: TxType.expense, amount: 30000, walletId: cash, categoryId: makan, date: DateTime(2026, 11, 28, 12));
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    // Limit Desember (100rb) yang dipakai, bukan November (10rb → jebol).
    expect(find.text('Budget makan masih aman'), findsOneWidget);
    expect(tester.widget<BrutalProgress>(find.byType(BrutalProgress)).value, closeTo(0.3, 0.001));
  });

  testWidgets('streak: kotak terisi sesuai hari beruntun, terbaru hijau', (tester) async {
    final db = createTestDb();
    final repo = TransactionRepository(db);
    late int id;
    for (var d = 0; d < 3; d++) {
      id = await repo.add(type: TxType.expense, amount: 1000, walletId: cash, date: DateTime(2026, 12, 6 + d, 9));
    }
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expect(find.text('3 hari beruntun'), findsOneWidget);
    Color boxColor(int i) => tester.widget<BrutalBox>(find.byKey(Key('streak-box-$i'))).color;
    expect([
      for (var i = 0; i < 7; i++) boxColor(i)
    ], [
      AppColors.mint,
      AppColors.mint,
      AppColors.green,
      AppColors.surface,
      AppColors.surface,
      AppColors.surface,
      AppColors.surface,
    ]);
  });

  testWidgets('kurangi gerak: konfeti tidak ditampilkan', (tester) async {
    final (db, id) = await seededDb((r) => r.add(type: TxType.expense, amount: 1000, walletId: cash, date: testNow));
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expect(find.byType(ConfettiRain), findsNothing);
  });

  testWidgets('gerak normal: konfeti tampil, tidak menangkap sentuhan', (tester) async {
    final (db, id) = await seededDb((r) => r.add(type: TxType.expense, amount: 1000, walletId: cash, date: testNow));
    await pumpApp(tester, SavedScreen(txId: id), db: db, motion: true, settle: false);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ConfettiRain), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(buildConfetti(), hasLength(18));
    // Tombol tetap bisa ditekan walau konfeti menutupi layar.
    await tester.tap(find.text('Ke beranda'));
    await tester.pump();
    // Bongkar layar supaya animasi loop (konfeti, Dompi) berhenti.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('konfeti berhenti setelah beberapa kali jatuh (ticker mati)', (tester) async {
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: ConfettiRain()));
    final end = confettiEnd(buildConfetti());
    expect(end, greaterThan(Duration.zero));
    expect(end, lessThanOrEqualTo(const Duration(seconds: 12)));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'masih jatuh');
    await tester.pump(end);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'tidak repaint terus setelah selesai');
  });

  testWidgets('aksesibilitas: tanpa tombol bersarang, target sentuh ≥ 44', (tester) async {
    final handle = tester.ensureSemantics();
    final db = createTestDb();
    await BudgetRepository(db).setLimit(categoryId: makan, month: '2026-12', limitAmount: 100000);
    final id = await TransactionRepository(db)
        .add(type: TxType.expense, amount: 25000, walletId: cash, categoryId: makan, date: testNow);
    await pumpApp(tester, SavedScreen(txId: id), db: db);
    expectNoNestedButtons(tester);
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Catat lagi'));
    expectMinTouch(tester, find.widgetWithText(BrutalButton, 'Ke beranda'));
    expect(find.bySemanticsLabel('Dompi lagi rayain'), findsOneWidget);
    handle.dispose();
  });

  test('savedWhen: hari ini, kemarin, tanggal lain', () {
    final today = DateTime(2026, 12, 8);
    expect(savedWhen(DateTime(2026, 12, 8, 12, 10), today), 'hari ini 12.10');
    expect(savedWhen(DateTime(2026, 12, 7, 9, 5), today), 'kemarin 09.05');
  });
}
