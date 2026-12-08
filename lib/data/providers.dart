// Pintu masuk lapisan data untuk UI (impor juga database.dart untuk tipe
// tabel seperti Wallet, Transaction, TxType). UI hanya memakai provider di sini,
// tidak menulis query sendiri. Stream = data tampil (realtime), method
// repository (Future) = aksi.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'business_rules.dart';
import 'database.dart';
import 'models.dart';
import 'repositories/budget_repository.dart';
import 'repositories/category_repository.dart';
import 'repositories/debt_repository.dart';
import 'repositories/goal_repository.dart';
import 'repositories/settings_repository.dart';
import 'repositories/transaction_repository.dart';
import 'repositories/wallet_repository.dart';

export 'business_rules.dart';
export 'models.dart';
export 'repositories/budget_repository.dart';
export 'repositories/category_repository.dart';
export 'repositories/debt_repository.dart';
export 'repositories/goal_repository.dart';
export 'repositories/settings_repository.dart';
export 'repositories/transaction_repository.dart';
export 'repositories/wallet_repository.dart';

// ─── Inti ────────────────────────────────────────────────────────────────

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Sumber waktu "sekarang"; override di test supaya deterministik.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Tanggal "hari ini" (lokal, jam 00.00) dari [clockProvider].
///
/// Berganti otomatis saat lewat tengah malam (Timer ke 00.00 berikutnya).
/// Timer bisa terlewat saat app di background, jadi UI **wajib** memanggil
/// `refresh()` ketika app kembali aktif, mis. di root widget:
///
/// ```dart
/// @override
/// void didChangeAppLifecycleState(AppLifecycleState state) {
///   if (state == AppLifecycleState.resumed) {
///     ref.read(todayProvider.notifier).refresh();
///   }
/// }
/// ```
///
/// Semua provider "bulan/hari berjalan" (streak, ringkasan bulan, budget)
/// watch provider ini, jadi ikut berganti tanpa perubahan DB.
final todayProvider =
    NotifierProvider<TodayNotifier, DateTime>(TodayNotifier.new);

class TodayNotifier extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.watch(clockProvider);
    ref.onDispose(() => _timer?.cancel());
    return _readAndSchedule();
  }

  /// Baca ulang jam; state hanya berubah jika tanggalnya berganti.
  void refresh() {
    final today = _readAndSchedule();
    if (today != state) state = today;
  }

  DateTime _readAndSchedule() {
    final now = ref.read(clockProvider)().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final next = DateTime(now.year, now.month, now.day + 1);
    _timer?.cancel();
    // +1 ms supaya pasti sudah lewat 00.00; kalau Timer kecepetan,
    // refresh() menjadwalkan ulang sendiri.
    _timer =
        Timer(next.difference(now) + const Duration(milliseconds: 1), refresh);
    return today;
  }
}

// ─── Repository (aksi) ───────────────────────────────────────────────────

final walletRepositoryProvider =
    Provider((ref) => WalletRepository(ref.watch(dbProvider)));
final transactionRepositoryProvider =
    Provider((ref) => TransactionRepository(ref.watch(dbProvider)));
final categoryRepositoryProvider =
    Provider((ref) => CategoryRepository(ref.watch(dbProvider)));
final budgetRepositoryProvider =
    Provider((ref) => BudgetRepository(ref.watch(dbProvider)));
final goalRepositoryProvider =
    Provider((ref) => GoalRepository(ref.watch(dbProvider)));
final debtRepositoryProvider =
    Provider((ref) => DebtRepository(ref.watch(dbProvider)));
final settingsRepositoryProvider =
    Provider((ref) => SettingsRepository(ref.watch(dbProvider)));

// ─── Dompet ──────────────────────────────────────────────────────────────

/// Dompet aktif (tidak diarsipkan) + saldo.
final walletsProvider = StreamProvider<List<WalletWithBalance>>(
    (ref) => ref.watch(walletRepositoryProvider).watchWallets());

/// Semua dompet termasuk yang diarsipkan + saldo.
final allWalletsProvider = StreamProvider<List<WalletWithBalance>>((ref) =>
    ref.watch(walletRepositoryProvider).watchWallets(includeArchived: true));

/// Dompet yang diarsipkan + saldo (mis. bagian "Arsip" di layar Dompet).
final archivedWalletsProvider = StreamProvider<List<WalletWithBalance>>((ref) =>
    ref
        .watch(walletRepositoryProvider)
        .watchWallets(includeArchived: true)
        .map((list) => list.where((w) => w.wallet.archived).toList()));

/// Satu dompet + saldo (termasuk arsip); null jika sudah dihapus.
final walletProvider = StreamProvider.family<WalletWithBalance?, int>(
    (ref, id) => ref.watch(walletRepositoryProvider).watchWallet(id));

/// Pilihan dompet di Catat: dompet aktif + dompet lama transaksi yang
/// sedang diedit walau sudah diarsipkan. Argumen: id dompet asal & tujuan
/// transaksi lama, mis. `(from: tx.walletId, to: tx.toWalletId)`;
/// `(from: null, to: null)` untuk transaksi baru (= [walletsProvider]).
final walletChoicesProvider =
    StreamProvider.family<List<WalletWithBalance>, ({int? from, int? to})>(
        (ref, keep) {
  return ref
      .watch(walletRepositoryProvider)
      .watchWallets(includeArchived: true)
      .map((list) => list
          .where(
              (w) => !w.wallet.archived || w.id == keep.from || w.id == keep.to)
          .toList());
});

/// Total saldo dompet aktif.
final totalBalanceProvider = StreamProvider<int>(
    (ref) => ref.watch(walletRepositoryProvider).watchTotalBalance());

// ─── Transaksi ───────────────────────────────────────────────────────────

/// N transaksi terbaru (Beranda pakai 5).
final recentTransactionsProvider = StreamProvider.family<List<TxView>, int>(
    (ref, limit) =>
        ref.watch(transactionRepositoryProvider).watchRecent(limit: limit));

/// Daftar transaksi dengan filter/cari/pagination (Riwayat).
final transactionsProvider = StreamProvider.family<List<TxView>, TxFilter>(
    (ref, filter) =>
        ref.watch(transactionRepositoryProvider).watchTransactions(filter));

/// Riwayat dikelompokkan per hari + total bersih harian. Paging: naikkan
/// `limit` (mis. 50, 100, 150, ...) supaya grup hari tidak terpotong antar
/// halaman; cek [transactionCountProvider] untuk tahu masih ada sisa.
final transactionDaysProvider =
    StreamProvider.family<List<TxDayGroup>, TxFilter>((ref, filter) => ref
        .watch(transactionRepositoryProvider)
        .watchTransactions(filter)
        .map(groupTxByDay));

/// Jumlah total transaksi yang cocok dengan filter (limit/offset diabaikan).
final transactionCountProvider = StreamProvider.family<int, TxFilter>(
    (ref, filter) => ref
        .watch(transactionRepositoryProvider)
        .watchCount(filter.copyWith(limit: 0, offset: 0)));

/// Satu transaksi lengkap (layar edit); null jika sudah dihapus.
final transactionProvider = StreamProvider.family<TxView?, int>(
    (ref, id) => ref.watch(transactionRepositoryProvider).watchById(id));

/// Pemasukan/pengeluaran satu bulan (transfer tidak dihitung).
/// Argumen: bulan apa saja di dalam bulan tsb, mis. `DateTime(2026, 3)`.
final monthSummaryProvider = StreamProvider.family<MonthSummary, DateTime>(
    (ref, month) => ref
        .watch(transactionRepositoryProvider)
        .watchMonthSummary(DateTime(month.year, month.month)));

/// Ringkasan bulan berjalan (chip ▲ masuk / ▼ keluar di Beranda).
final currentMonthSummaryProvider = StreamProvider<MonthSummary>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(transactionRepositoryProvider)
      .watchMonthSummary(DateTime(today.year, today.month));
});

/// Total pengeluaran per kategori di satu bulan.
final expenseByCategoryProvider =
    StreamProvider.family<List<CategoryTotal>, DateTime>((ref, month) => ref
        .watch(transactionRepositoryProvider)
        .watchExpenseByCategory(DateTime(month.year, month.month)));

/// Streak hari berturut-turut yang punya transaksi (ikut [todayProvider]).
final streakProvider = StreamProvider<int>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(transactionRepositoryProvider).watchStreak(() => today);
});

// ─── Kategori ────────────────────────────────────────────────────────────

/// Semua kategori.
final categoriesProvider = StreamProvider<List<Category>>(
    (ref) => ref.watch(categoryRepositoryProvider).watchCategories());

/// Kategori per tipe (expense/income) untuk baris kategori di Catat.
final categoriesByTypeProvider = StreamProvider.family<List<Category>, TxType>(
    (ref, type) =>
        ref.watch(categoryRepositoryProvider).watchCategories(type: type));

/// Satu kategori (layar edit kategori); null jika sudah dihapus.
final categoryProvider = StreamProvider.family<Category?, int>(
    (ref, id) => ref.watch(categoryRepositoryProvider).watchById(id));

// ─── Budget ──────────────────────────────────────────────────────────────

/// Budget satu bulan (`yyyy-MM`) + terpakai, status, sisa per hari.
/// Sisa per hari dihitung terhadap [todayProvider].
final budgetsProvider =
    StreamProvider.family<List<BudgetUsage>, String>((ref, month) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(budgetRepositoryProvider)
      .watchBudgets(month, today: () => today);
});

/// Budget bulan berjalan (ikut [todayProvider]).
final currentBudgetsProvider = StreamProvider<List<BudgetUsage>>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(budgetRepositoryProvider)
      .watchBudgets(monthKey(today), today: () => today);
});

/// Budget bulan berjalan dengan status terburuk (kartu peringatan Beranda);
/// null jika semua aman.
final worstBudgetProvider = StreamProvider<BudgetUsage?>((ref) {
  final today = ref.watch(todayProvider);
  return ref
      .watch(budgetRepositoryProvider)
      .watchWorstBudget(monthKey(today), today: () => today);
});

/// Kunci bulan berjalan `yyyy-MM` (ikut [todayProvider]).
final currentMonthKeyProvider =
    Provider<String>((ref) => monthKey(ref.watch(todayProvider)));

// ─── Target ──────────────────────────────────────────────────────────────

final goalsProvider = StreamProvider<List<GoalProgress>>(
    (ref) => ref.watch(goalRepositoryProvider).watchGoals());

final goalDepositsProvider = StreamProvider.family<List<GoalDeposit>, int>(
    (ref, goalId) => ref.watch(goalRepositoryProvider).watchDeposits(goalId));

// ─── Utang ───────────────────────────────────────────────────────────────

/// Utang/piutang; argumen null = semua arah.
final debtsProvider = StreamProvider.family<List<DebtView>, DebtDirection?>(
    (ref, direction) =>
        ref.watch(debtRepositoryProvider).watchDebts(direction: direction));

final debtSummaryProvider = StreamProvider<DebtSummary>(
    (ref) => ref.watch(debtRepositoryProvider).watchSummary());

final debtPaymentsProvider = StreamProvider.family<List<DebtPayment>, int>(
    (ref, debtId) => ref.watch(debtRepositoryProvider).watchPayments(debtId));

// ─── Settings ────────────────────────────────────────────────────────────

/// Nilai mentah satu kunci (lihat [SettingKeys]).
final settingStringProvider = StreamProvider.family<String?, String>(
    (ref, key) => ref.watch(settingsRepositoryProvider).watchString(key));

/// Nilai bool satu kunci; null jika belum pernah diset.
final settingBoolProvider = StreamProvider.family<bool?, String>(
    (ref, key) => ref.watch(settingsRepositoryProvider).watchBool(key));

/// Nilai int satu kunci; null jika belum pernah diset.
final settingIntProvider = StreamProvider.family<int?, String>(
    (ref, key) => ref.watch(settingsRepositoryProvider).watchInt(key));

/// Saldo disembunyikan di Beranda (default false).
final hideBalanceProvider = StreamProvider<bool>((ref) => ref
    .watch(settingsRepositoryProvider)
    .watchBool(SettingKeys.hideBalance)
    .map((v) => v ?? false));

/// Nama panggilan (null jika belum onboarding).
final nicknameProvider = StreamProvider<String?>((ref) =>
    ref.watch(settingsRepositoryProvider).watchString(SettingKeys.nickname));

// ─── Kompatibilitas layar lama (lib/features/) ───────────────────────────
// Dipertahankan supaya home/add lama tetap jalan. Untuk layar baru pakai
// walletsProvider, recentTransactionsProvider(5), categoriesByTypeProvider.

/// Lama (dipakai lib/features/); layar baru pakai walletsProvider.
final walletBalancesProvider =
    StreamProvider((ref) => ref.watch(dbProvider).watchWalletBalances());

/// Lama (dipakai lib/features/); layar baru pakai recentTransactionsProvider.
final recentTxProvider =
    StreamProvider((ref) => ref.watch(dbProvider).watchRecent(limit: 10));

/// Lama (dipakai lib/features/); layar baru pakai categoriesByTypeProvider(TxType.expense).
final expenseCategoriesProvider = FutureProvider((ref) {
  final db = ref.watch(dbProvider);
  return (db.select(db.categories)
        ..where((c) => c.type.equalsValue(TxType.expense)))
      .get();
});
