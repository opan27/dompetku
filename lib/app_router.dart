import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_flavor.dart';
import 'data/database.dart' show TxType;

import 'features/account/account_screen.dart';
import 'features/add/add_screen.dart';
import 'features/auto_capture/auto_capture_screen.dart';
import 'features/backup/backup_screen.dart';
import 'features/bills/bills_screen.dart';
import 'features/budget/budget_screen.dart';
import 'features/capture/capture_prompt_controller.dart';
import 'features/categories/categories_screen.dart';
import 'features/debts/debts_screen.dart';
import 'features/export/export_screen.dart';
import 'features/dev/gallery_screen.dart';
import 'features/history/history_screen.dart';
import 'features/home/home_screen.dart';
import 'features/intro/intro_screen.dart';
import 'features/intro/nickname_screen.dart';
import 'features/lock/app_lock_controller.dart';
import 'features/lock/change_pin_screen.dart';
import 'features/lock/pin_screen.dart';
import 'features/receipt/receipt_detail_screen.dart';
import 'features/saved/saved_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/stats/stats_screen.dart';
import 'features/wallets/wallets_screen.dart';

/// Peta route Dompetku. Pakai konstanta ini, jangan tulis path manual.
///
/// ```
/// /lock                 PIN (di luar shell)
/// /intro                Intro, hanya selama belum ada PIN (instalasi baru)
/// /intro/nama           Nama panggilan (back → Intro), lalu /lock (Buat PIN)
/// ── shell (nav bawah) ──
/// /home                 Beranda        (tab 0)
/// /stats                Statistik      (tab 1)
/// /budget               Budget & Target (tab 2)
/// /account              Akun           (tab 3)
/// ── di luar shell (layar penuh, push di atas shell) ──
/// /add                  Catat baru;  /add?id=12 = edit transaksi 12;
///                       ?type=transfer&to=5 = bayar tagihan ke dompet 5;
///                       ?scan=1 = langsung scan struk
/// /saved?id=12          Tersimpan (setelah catat baru transaksi 12)
/// /history              Riwayat
/// /receipt?id=5         Detail struk 5 (dari Riwayat; tanpa id → Riwayat)
/// /wallets              Dompet
/// /debts                Utang & piutang
/// /categories           Kelola kategori
/// /backup               Backup & pulihkan
/// /bills                Tagihan rutin + pengingat
/// /auto-capture         Catat otomatis dari notifikasi (Android, flavor full;
///                       di lite dialihkan ke /account)
/// /export               Export CSV/Excel/PDF
/// /change-pin           Ubah PIN (pop dengan pesan snackbar)
/// /dev/gallery          Galeri komponen (hanya debug)
/// ```
abstract final class AppRoutes {
  static const lock = '/lock';
  static const intro = '/intro';
  static const introNameSegment = 'nama';
  static const introName = '$intro/$introNameSegment';
  static const home = '/home';
  static const stats = '/stats';
  static const budget = '/budget';
  static const account = '/account';
  static const add = '/add';
  static const savedPath = '/saved';
  static const history = '/history';
  static const receiptPath = '/receipt';
  static const wallets = '/wallets';
  static const debts = '/debts';
  static const categories = '/categories';
  static const backup = '/backup';
  static const bills = '/bills';
  static const autoCapture = '/auto-capture';
  static const export = '/export';
  static const changePin = '/change-pin';
  static const gallery = GalleryScreen.routePath;

  /// Path edit transaksi, mis. `context.push(AppRoutes.edit(12))`.
  static String edit(int txId) => '$add?id=$txId';

  /// Catat baru yang langsung membuka scan struk (tombol cepat Beranda).
  static const addScan = '$add?scan=1';

  /// Path layar Tersimpan untuk transaksi [txId], mis. `/saved?id=12`.
  static String saved(int txId) => '$savedPath?id=$txId';

  /// Path Detail Struk, mis. `context.push(AppRoutes.receipt(5))`.
  static String receipt(int receiptId) => '$receiptPath?id=$receiptId';

  /// Route alur pertama kali (Intro & nama panggilan).
  static bool isIntro(String location) => location == intro || location.startsWith('$intro/');

  /// Urutan tab di nav bawah (indeks = indeks [BrutalBottomNav]).
  static const tabs = [home, stats, budget, account];
}

/// Bikin router baru. [initialLocation] bisa diganti di test.
///
/// [lock] = penjaga kunci aplikasi: selama terkunci, route apa pun dialihkan
/// ke /lock (tab yang sedang dibuka diingat untuk tujuan setelah buka kunci).
/// Belum ada PIN → dialihkan ke /intro dulu; /intro hanya bisa dibuka selama
/// belum ada PIN.
/// null = tanpa penjaga (test route biasa).
///
/// [flavor] = varian build; di lite route catat otomatis tidak tersedia.
GoRouter buildRouter({
  String initialLocation = AppRoutes.lock,
  AppLockController? lock,
  AppFlavor? flavor,
}) {
  final hasAutoCapture = (flavor ?? currentAppFlavor()).hasNotificationListener;
  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: lock,
    redirect: lock == null ? null : (_, state) => _lockRedirect(lock, state),
    routes: [
      GoRoute(path: AppRoutes.lock, builder: (_, __) => const PinScreen()),
      GoRoute(
        path: AppRoutes.intro,
        builder: (_, __) => const IntroScreen(),
        routes: [
          GoRoute(path: AppRoutes.introNameSegment, builder: (_, __) => const NicknameScreen()),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(shell: shell),
        branches: [
          _tab(AppRoutes.home, const HomeScreen()),
          _tab(AppRoutes.stats, const StatsScreen()),
          _tab(AppRoutes.budget, const BudgetScreen()),
          _tab(AppRoutes.account, const AccountScreen()),
        ],
      ),
      GoRoute(
        path: AppRoutes.add,
        builder: (_, state) => AddScreen(
          txId: _txId(state),
          initialType: _txType(state),
          walletId: _int(state, 'wallet') ?? _int(state, 'from'),
          toWalletId: _int(state, 'to'),
          autoScan: state.uri.queryParameters['scan'] == '1',
        ),
      ),
      // Tanpa id yang valid → Beranda.
      GoRoute(
        path: AppRoutes.savedPath,
        redirect: (_, state) => _int(state, 'id') == null ? AppRoutes.home : null,
        builder: (_, state) => SavedScreen(txId: _int(state, 'id')!),
      ),
      GoRoute(path: AppRoutes.history, builder: (_, state) => HistoryScreen(walletId: _int(state, 'wallet'))),
      GoRoute(
        path: AppRoutes.receiptPath,
        redirect: (_, state) => _int(state, 'id') == null ? AppRoutes.history : null,
        builder: (_, state) => ReceiptDetailScreen(receiptId: _int(state, 'id')!),
      ),
      _page(AppRoutes.wallets, const WalletsScreen()),
      _page(AppRoutes.debts, const DebtsScreen()),
      _page(AppRoutes.categories, const CategoriesScreen()),
      _page(AppRoutes.backup, const BackupScreen()),
      _page(AppRoutes.bills, const BillsScreen()),
      // Lite: tanpa pembaca notifikasi → balik ke Akun.
      GoRoute(
        path: AppRoutes.autoCapture,
        redirect: (_, __) => hasAutoCapture ? null : AppRoutes.account,
        builder: (_, __) => const AutoCaptureScreen(),
      ),
      _page(AppRoutes.export, const ExportScreen()),
      _page(AppRoutes.changePin, const ChangePinScreen()),
      // Galeri komponen: hanya ada di build debug, tidak ikut rilis.
      if (kDebugMode) _page(AppRoutes.gallery, const GalleryScreen()),
    ],
  );
}

String? _lockRedirect(AppLockController lock, GoRouterState state) {
  final location = state.matchedLocation;
  // Intro hanya untuk instalasi baru; PIN sudah ada / belum dicek → kunci.
  if (AppRoutes.isIntro(location)) {
    if (lock.needsSetup) return null;
    return lock.isLocked ? AppRoutes.lock : AppRoutes.home;
  }
  if (!lock.isLocked) return null;
  // Belum ada PIN & intro belum dilewati → Intro (stack diganti, jadi back
  // di Intro keluar aplikasi, bukan kembali ke layar kunci).
  if (lock.needsSetup && !lock.introDone) return AppRoutes.intro;
  if (location == AppRoutes.lock) return null;
  lock.rememberLocation(location);
  return AppRoutes.lock;
}

StatefulShellBranch _tab(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (_, __) => screen)],
    );

// Route level atas = navigator root, jadi tampil penuh di atas shell (tanpa nav bawah).
GoRoute _page(String path, Widget screen) => GoRoute(path: path, builder: (_, __) => screen);

/// ID transaksi untuk mode edit: `?id=12` atau `extra: 12`.
int? _txId(GoRouterState state) {
  final extra = state.extra;
  if (extra is int) return extra;
  return _int(state, 'id');
}

int? _int(GoRouterState state, String key) => int.tryParse(state.uri.queryParameters[key] ?? '');

/// Tipe isian awal Catat: `?type=expense|income|transfer`; lainnya diabaikan.
TxType? _txType(GoRouterState state) {
  final name = state.uri.queryParameters['type'];
  for (final t in TxType.values) {
    if (t.name == name) return t;
  }
  return null;
}

/// Router aplikasi. Override di test lewat `routerProvider.overrideWith`.
final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(lock: ref.read(appLockProvider), flavor: ref.read(appFlavorProvider));
  ref.onDispose(router.dispose);
  // Tampung draft clipboard/share sejak app jalan (mis. share saat masih
  // terkunci); kartunya baru ditawarkan saat shell tampil.
  ref.listen(capturePromptQueueProvider, (_, __) {});
  ref.listen(captureMessageQueueProvider, (_, __) {});
  return router;
});
