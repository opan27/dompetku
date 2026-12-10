// Provider layar Budget & Target (PRD §6.9). UI cukup impor file ini
// (sudah mengekspor providers.dart). Stream = data tampil (realtime);
// aksi lewat `budgetRepositoryProvider` / `goalRepositoryProvider`.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

export 'providers.dart';

// ─── Budget ──────────────────────────────────────────────────────────────

/// Ringkasan Budget satu periode: kategori ber-budget (terpakai, limit, %,
/// status, sisa per hari), kategori pengeluaran tanpa budget, total, jebol,
/// dan info "salin dari bulan lalu" (= periode sebelumnya).
///
/// Argumen: bulan kunci periode, mis. `DateTime(2026, 3)` (tanggal
/// diabaikan) → periode kunci `2026-03` sesuai pengaturan periode. Sisa per
/// hari dihitung terhadap [todayProvider]; `overview.period` berisi label.
final budgetOverviewProvider = StreamProvider.autoDispose.family<BudgetOverview, DateTime>((ref, month) async* {
  final today = ref.watch(todayProvider);
  final repo = ref.watch(budgetRepositoryProvider);
  final period = await ref.watch(budgetPeriodForMonthProvider(month).future);
  yield* repo.watchPeriodOverview(period, today: () => today);
});

/// [budgetOverviewProvider] untuk periode berjalan (ikut
/// [currentPeriodProvider]). Label: `o.period!.labelFor(o.today,
/// markEstimate: true)`, sisa hari: `o.remainingDays`.
final currentBudgetOverviewProvider = StreamProvider<BudgetOverview>((ref) async* {
  final today = ref.watch(todayProvider);
  final repo = ref.watch(budgetRepositoryProvider);
  final period = await ref.watch(currentPeriodProvider.future);
  yield* repo.watchPeriodOverview(period, today: () => today);
});

// ─── Target ──────────────────────────────────────────────────────────────

/// Semua target + acuan hari ini (sisa hari tenggat, ada yang selesai,
/// target terdekat tercapai).
final goalsOverviewProvider = StreamProvider<GoalsOverview>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(goalRepositoryProvider).watchGoals().map((goals) => GoalsOverview(goals: goals, today: today));
});

/// Satu target; null jika sudah dihapus.
final goalProvider =
    StreamProvider.autoDispose.family<GoalProgress?, int>((ref, id) => ref.watch(goalRepositoryProvider).watchGoal(id));

/// Riwayat setoran satu target + transfer Celengan terkait.
final goalDepositViewsProvider = StreamProvider.autoDispose
    .family<List<GoalDepositView>, int>((ref, goalId) => ref.watch(goalRepositoryProvider).watchDepositViews(goalId));

/// Id dompet Celengan; null jika belum pernah dibuat.
final celenganWalletIdProvider =
    StreamProvider<int?>((ref) => ref.watch(settingsRepositoryProvider).watchInt(SettingKeys.celenganWalletId));

/// Pilihan dompet asal untuk "+ Tabung" (potong saldo): dompet aktif selain
/// Celengan.
final depositSourceWalletsProvider = Provider<AsyncValue<List<WalletWithBalance>>>((ref) {
  final wallets = ref.watch(walletsProvider);
  final celengan = ref.watch(celenganWalletIdProvider);
  if (celengan is AsyncError) {
    return AsyncError(celengan.error!, celengan.stackTrace!);
  }
  if (!celengan.hasValue) return const AsyncLoading();
  final id = celengan.value;
  return wallets.whenData((list) => list.where((w) => w.id != id).toList(growable: false));
});
