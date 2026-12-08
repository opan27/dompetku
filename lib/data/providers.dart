// Pintu masuk lapisan data untuk UI (impor juga database.dart untuk tipe
// tabel seperti Wallet, Transaction, TxType). UI hanya memakai provider di sini,
// tidak menulis query sendiri. Stream = data tampil (realtime), method
// repository (Future) = aksi.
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
  final now = ref.watch(clockProvider)();
  return ref
      .watch(transactionRepositoryProvider)
      .watchMonthSummary(DateTime(now.year, now.month));
});

/// Total pengeluaran per kategori di satu bulan.
final expenseByCategoryProvider =
    StreamProvider.family<List<CategoryTotal>, DateTime>((ref, month) => ref
        .watch(transactionRepositoryProvider)
        .watchExpenseByCategory(DateTime(month.year, month.month)));

/// Streak hari berturut-turut yang punya transaksi.
final streakProvider = StreamProvider<int>((ref) => ref
    .watch(transactionRepositoryProvider)
    .watchStreak(ref.watch(clockProvider)));

// ─── Kategori ────────────────────────────────────────────────────────────

/// Semua kategori.
final categoriesProvider = StreamProvider<List<Category>>(
    (ref) => ref.watch(categoryRepositoryProvider).watchCategories());

/// Kategori per tipe (expense/income) untuk baris kategori di Catat.
final categoriesByTypeProvider = StreamProvider.family<List<Category>, TxType>(
    (ref, type) =>
        ref.watch(categoryRepositoryProvider).watchCategories(type: type));

// ─── Budget ──────────────────────────────────────────────────────────────

/// Budget satu bulan (`yyyy-MM`) + terpakai, status, sisa per hari.
final budgetsProvider = StreamProvider.family<List<BudgetUsage>, String>(
    (ref, month) => ref
        .watch(budgetRepositoryProvider)
        .watchBudgets(month, today: ref.watch(clockProvider)));

/// Budget bulan berjalan.
final currentBudgetsProvider = StreamProvider<List<BudgetUsage>>((ref) {
  final clock = ref.watch(clockProvider);
  return ref
      .watch(budgetRepositoryProvider)
      .watchBudgets(monthKey(clock()), today: clock);
});

/// Budget bulan berjalan dengan status terburuk (kartu peringatan Beranda);
/// null jika semua aman.
final worstBudgetProvider = StreamProvider<BudgetUsage?>((ref) {
  final clock = ref.watch(clockProvider);
  return ref
      .watch(budgetRepositoryProvider)
      .watchWorstBudget(monthKey(clock()), today: clock);
});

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
