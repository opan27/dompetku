// Helper bersama untuk widget test Dompetku.
//
// Ringkas cara pakai:
//
// * Komponen murni (tanpa provider):
//     await tester.pumpWidget(wrap(BrutalButton(...)));
//
// * Layar yang butuh provider (DB, jam, todayProvider):
//     final container = await pumpApp(tester, const HomeScreen());
//     // DB in-memory baru per test (seed default ikut), jam tetap [testNow],
//     // todayProvider tanpa Timer, reduce motion aktif (Dompi diam).
//     final db = container.read(dbProvider); // untuk menyiapkan data
//
// * Lewat router asli (shell + nav bawah):
//     await pumpRouterApp(tester, initialLocation: '/stats');
//
// * Atur jam / DB sendiri:
//     final clock = TestClock(DateTime(2026, 1, 31, 23, 59));
//     await pumpApp(tester, screen, clock: clock, db: createTestDb());
//     clock.now = DateTime(2026, 2, 1, 0, 1);
//     container.read(todayProvider.notifier).refresh();
//
// * Kurangi gerak saja (tanpa pumpApp): panggil `reduceMotion(tester)` di awal
//   test, atau bungkus widget dengan `withReducedMotion(...)`.
//
// Catatan: DB ditutup otomatis lewat addTearDown, stream Drift ditutup sinkron
// supaya tidak muncul "A Timer is still pending".
import 'package:dompetku/app_router.dart';
import 'package:dompetku/core/app_flavor.dart';
import 'package:dompetku/core/theme.dart';
import 'package:dompetku/data/database.dart';
import 'package:dompetku/data/providers.dart';
import 'package:dompetku/features/lock/app_lock_controller.dart';
import 'package:dompetku/main.dart';
import 'package:dompetku/services/ocr/receipt_photo_sweeper.dart';
import 'package:dompetku/services/temp_files.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Bungkus komponen dengan tema Dompetku di tengah layar.
Widget wrap(Widget child) => MaterialApp(
      theme: buildTheme(),
      home: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24), child: child))),
    );

/// Pastikan ukuran [finder] memenuhi target sentuh minimum.
void expectMinTouch(WidgetTester tester, Finder finder) {
  final size = tester.getSize(finder);
  expect(size.width, greaterThanOrEqualTo(AppSize.minTouch), reason: 'lebar < 44');
  expect(size.height, greaterThanOrEqualTo(AppSize.minTouch), reason: 'tinggi < 44');
}

/// Pastikan tidak ada node semantik tombol yang punya turunan tombol
/// (TalkBack/VoiceOver tidak bisa memilih tombol di dalam tombol).
/// Butuh `tester.ensureSemantics()` aktif.
void expectNoNestedButtons(WidgetTester tester) {
  final root = tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!;
  void visit(SemanticsNode node, String? buttonAncestor) {
    final data = node.getSemanticsData();
    final isButton = data.hasFlag(SemanticsFlag.isButton);
    if (isButton && buttonAncestor != null) {
      fail('Tombol "${data.label}" ada di dalam tombol "$buttonAncestor"');
    }
    final next = isButton ? data.label : buttonAncestor;
    node.visitChildren((child) {
      visit(child, next);
      return true;
    });
  }

  visit(root, null);
}

// ─── Waktu ───────────────────────────────────────────────────────────────

/// "Sekarang" bawaan test: Selasa, 8 Des 2026 10.00.
final testNow = DateTime(2026, 12, 8, 10);

/// Jam yang bisa diganti di tengah test (`clock.now = ...`).
class TestClock {
  TestClock([DateTime? now]) : now = now ?? testNow;
  DateTime now;
  DateTime call() => now;
}

/// [TodayNotifier] tanpa Timer tengah malam (Timer di test bikin
/// "A Timer is still pending"). Ganti tanggal dengan mengubah jam lalu
/// memanggil `refresh()`.
class TestTodayNotifier extends TodayNotifier {
  @override
  DateTime build() => _today();

  @override
  void refresh() {
    final today = _today();
    if (today != state) state = today;
  }

  DateTime _today() {
    final now = ref.watch(clockProvider)().toLocal();
    return DateTime(now.year, now.month, now.day);
  }
}

// ─── Database ────────────────────────────────────────────────────────────

/// DB SQLite in-memory baru (seed default ikut jalan), ditutup di tearDown.
AppDatabase createTestDb() {
  final db = AppDatabase(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
  addTearDown(db.close);
  return db;
}

// ─── Provider ────────────────────────────────────────────────────────────

/// Override standar: DB in-memory, jam tetap, todayProvider tanpa Timer.
List<Override> testOverrides({AppDatabase? db, DateTime Function()? clock}) => [
      dbProvider.overrideWithValue(db ?? createTestDb()),
      clockProvider.overrideWithValue(clock ?? TestClock().call),
      todayProvider.overrideWith(TestTodayNotifier.new),
      // Jangan sentuh folder sementara asli saat app dipompa.
      tempFilesProvider.overrideWith((_) => NoopTempFiles()),
      // Sapu foto struk yatim saat start: jangan sentuh path_provider.
      receiptPhotoSweeperProvider.overrideWith((_) => NoopReceiptPhotoSweeper()),
    ];

/// [ReceiptPhotoSweeper] yang tidak menyentuh DB maupun folder foto.
class NoopReceiptPhotoSweeper implements ReceiptPhotoSweeper {
  int runs = 0;

  @override
  Future<int> run({Duration minAge = const Duration(minutes: 10)}) async {
    runs++;
    return 0;
  }
}

/// [TempFiles] yang tidak menyapu apa pun (test yang tidak peduli file).
class NoopTempFiles extends TempFiles {
  int sweeps = 0;

  @override
  Future<int> sweep() async {
    sweeps++;
    return 0;
  }

  @override
  Future<void> deleteRestoreLeftovers() async {}

  final deleted = <String>[];

  @override
  Future<void> delete(String path) async => deleted.add(path);
}

/// Bungkus [child] dengan ProviderScope ber-[testOverrides] (+ [overrides]).
Widget wrapWithProviders(
  Widget child, {
  AppDatabase? db,
  DateTime Function()? clock,
  List<Override> overrides = const [],
}) =>
    ProviderScope(
      overrides: [...testOverrides(db: db, clock: clock), ...overrides],
      child: child,
    );

// ─── Reduce motion ───────────────────────────────────────────────────────

/// Aktifkan "kurangi gerak" di platform test: Dompi berhenti bob/pop,
/// jadi `pumpAndSettle` tidak menunggu animasi loop. Otomatis dibersihkan.
void reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Alternatif lokal: paksa `disableAnimations` hanya untuk subtree [child].
Widget withReducedMotion(Widget child) => Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child,
      ),
    );

/// Ukuran layar desain (390×844) supaya layout sama dengan kanvas.
void useDesignSize(WidgetTester tester, {Size size = const Size(390, 844)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

// ─── Pump ────────────────────────────────────────────────────────────────

/// Pompa satu layar di MaterialApp bertema + locale `id` + ProviderScope test.
/// Mengembalikan [ProviderContainer] untuk baca/siapkan data.
///
/// [motion] `false` (bawaan) = reduce motion aktif. [settle] `true` (bawaan)
/// = `pumpAndSettle` setelah pompa supaya stream DB pertama sudah masuk.
Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Widget child, {
  AppDatabase? db,
  DateTime Function()? clock,
  List<Override> overrides = const [],
  bool motion = false,
  bool settle = true,
  Size size = const Size(390, 844),
}) async {
  await initializeDateFormatting('id');
  useDesignSize(tester, size: size);
  if (!motion) reduceMotion(tester);
  await tester.pumpWidget(wrapWithProviders(
    MaterialApp(
      theme: buildTheme(),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: child,
    ),
    db: db,
    clock: clock,
    overrides: overrides,
  ));
  if (settle) await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byWidget(child)));
}

/// Pompa app utuh ([DompetkuApp]) dengan router baru mulai di [initialLocation].
///
/// [lockGuard] `true` = router memakai penjaga kunci asli ([appLockProvider]):
/// app mulai terkunci dan semua route dialihkan ke /lock sampai PIN benar.
Future<ProviderContainer> pumpRouterApp(
  WidgetTester tester, {
  String initialLocation = AppRoutes.home,
  bool lockGuard = false,
  AppDatabase? db,
  DateTime Function()? clock,
  List<Override> overrides = const [],
  bool motion = false,
  bool settle = true,
  Size size = const Size(390, 844),
}) async {
  await initializeDateFormatting('id');
  useDesignSize(tester, size: size);
  if (!motion) reduceMotion(tester);
  await tester.pumpWidget(wrapWithProviders(
    const DompetkuApp(),
    db: db,
    clock: clock,
    overrides: [
      routerProvider.overrideWith((ref) {
        final router = buildRouter(
          initialLocation: initialLocation,
          lock: lockGuard ? ref.read(appLockProvider) : null,
          flavor: ref.read(appFlavorProvider),
        );
        ref.onDispose(router.dispose);
        return router;
      }),
      ...overrides,
    ],
  ));
  if (settle) await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(DompetkuApp)));
}
