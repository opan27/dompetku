import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/widgets/widgets.dart';
import 'package:dompetku/features/account/account_screen.dart';
import 'package:dompetku/features/add/add_screen.dart';
import 'package:dompetku/features/auto_capture/auto_capture_screen.dart';
import 'package:dompetku/features/backup/backup_screen.dart';
import 'package:dompetku/features/bills/bills_screen.dart';
import 'package:dompetku/features/budget/budget_screen.dart';
import 'package:dompetku/features/categories/categories_screen.dart';
import 'package:dompetku/features/debts/debts_screen.dart';
import 'package:dompetku/features/export/export_screen.dart';
import 'package:dompetku/features/dev/gallery_screen.dart';
import 'package:dompetku/features/history/history_screen.dart';
import 'package:dompetku/features/home/home_screen.dart';
import 'package:dompetku/features/lock/pin_screen.dart';
import 'package:dompetku/features/stats/stats_screen.dart';
import 'package:dompetku/features/wallets/wallets_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers.dart';

GoRouter _router(ProviderContainer c) => c.read(routerProvider);

const _designSize = Size(390, 844);

void main() {
  final routes = <String, Type>{
    AppRoutes.home: HomeScreen,
    AppRoutes.stats: StatsScreen,
    AppRoutes.budget: BudgetScreen,
    AppRoutes.account: AccountScreen,
    AppRoutes.add: AddScreen,
    AppRoutes.history: HistoryScreen,
    AppRoutes.wallets: WalletsScreen,
    AppRoutes.debts: DebtsScreen,
    AppRoutes.categories: CategoriesScreen,
    AppRoutes.backup: BackupScreen,
    AppRoutes.bills: BillsScreen,
    AppRoutes.autoCapture: AutoCaptureScreen,
    AppRoutes.export: ExportScreen,
    AppRoutes.gallery: GalleryScreen,
  };
  const shellRoutes = {AppRoutes.home, AppRoutes.stats, AppRoutes.budget, AppRoutes.account};

  for (final MapEntry(key: path, value: type) in routes.entries) {
    testWidgets('route $path terbuka tanpa error', (tester) async {
      // Layar catat otomatis hanya ada di flavor full.
      await pumpRouterApp(tester, initialLocation: path, size: _designSize, overrides: [
        if (path == AppRoutes.autoCapture) appFlavorProvider.overrideWithValue(AppFlavor.full),
      ]);
      expect(tester.takeException(), isNull);
      expect(find.byType(type), findsOneWidget);
      // Nav bawah hanya ada di tab shell.
      expect(find.byType(BrutalBottomNav), shellRoutes.contains(path) ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('lite: /auto-capture dialihkan ke Akun', (tester) async {
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.autoCapture, size: _designSize);
    expect(tester.takeException(), isNull);
    expect(find.byType(AutoCaptureScreen), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(_router(c).routerDelegate.currentConfiguration.last.matchedLocation, AppRoutes.account);
  });

  testWidgets('route /lock terbuka tanpa error (di luar shell)', (tester) async {
    // PIN membaca flutter_secure_storage: kanal plugin di-mock (belum ada PIN).
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await pumpRouterApp(tester, initialLocation: AppRoutes.lock);
    expect(tester.takeException(), isNull);
    expect(find.byType(PinScreen), findsOneWidget);
    expect(find.byType(BrutalBottomNav), findsNothing);
  });

  testWidgets('edit: /add?id=12 & extra mengisi txId', (tester) async {
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.edit(12));
    expect(tester.widget<AddScreen>(find.byType(AddScreen)).txId, 12);
    _router(c).go(AppRoutes.add, extra: 7);
    await tester.pumpAndSettle();
    expect(tester.widget<AddScreen>(find.byType(AddScreen)).txId, 7);
    _router(c).go(AppRoutes.add);
    await tester.pumpAndSettle();
    expect(tester.widget<AddScreen>(find.byType(AddScreen)).txId, isNull);
  });

  testWidgets('nav bawah pindah tab', (tester) async {
    final c = await pumpRouterApp(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    final tabs = {'Statistik': StatsScreen, 'Target': BudgetScreen, 'Akun': AccountScreen, 'Beranda': HomeScreen};
    for (final MapEntry(key: label, value: type) in tabs.entries) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget, reason: label);
    }
    expect(_router(c).routerDelegate.currentConfiguration.uri.path, AppRoutes.home);
    expect(tester.widget<BrutalBottomNav>(find.byType(BrutalBottomNav)).currentIndex, 0);
  });

  testWidgets('tombol + membuka /add di atas shell, kembali ke tab semula', (tester) async {
    final c = await pumpRouterApp(tester, initialLocation: AppRoutes.stats);
    await tester.tap(find.byTooltip('Catat transaksi'));
    await tester.pumpAndSettle();
    expect(find.byType(AddScreen), findsOneWidget);
    expect(find.byType(BrutalBottomNav), findsNothing);
    expect(_router(c).routerDelegate.currentConfiguration.last.matchedLocation, AppRoutes.add);
    _router(c).pop();
    await tester.pumpAndSettle();
    expect(find.byType(StatsScreen), findsOneWidget);
  });

  testWidgets('menu Akun membuka layar kelola & tombol kembali', (tester) async {
    await pumpRouterApp(tester, initialLocation: AppRoutes.account);
    final menu = {
      'Backup & pulihkan': BackupScreen,
      'Kelola kategori': CategoriesScreen,
      'Dompet': WalletsScreen,
      'Riwayat': HistoryScreen,
    };
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    for (final MapEntry(key: label, value: type) in menu.entries) {
      await tester.scrollUntilVisible(find.text(label), 150, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsOneWidget, reason: label);
      // Isi layar tidak dicek di sini karena placeholder diganti bertahap oleh task M1.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountScreen), findsOneWidget);
    }
  });
}
