// Provider layar Statistik (T-20). UI cukup impor file ini; semua data
// realtime (ikut berubah setelah transaksi/kategori disimpan).
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'repositories/stats_repository.dart';

export 'repositories/stats_repository.dart';

final statsRepositoryProvider = Provider((ref) => StatsRepository(ref.watch(dbProvider)));

/// Data lengkap Statistik untuk satu **periode budget**: total keluar,
/// delta % vs periode sebelumnya, 6 batang periode, kategori (urut
/// terbesar), insight. Argumen: bulan kunci periode, mis. `DateTime(2026, 3)`
/// (tanggal diabaikan); bulan ±1 = periode sebelumnya/berikutnya. Label
/// periode: `data.period.labelFor(today)`.
/// autoDispose: stream periode yang tak lagi ditonton langsung ditutup.
final statsProvider = StreamProvider.autoDispose.family<StatsData, DateTime>((ref, month) async* {
  final repo = ref.watch(statsRepositoryProvider);
  final resolver = await ref.watch(budgetPeriodResolverProvider.future);
  yield* repo.watchPeriodStats(resolver.periodForMonth(month), resolver: resolver, today: () => resolver.today);
});

/// Statistik periode berjalan.
final currentStatsProvider = StreamProvider<StatsData>((ref) async* {
  final repo = ref.watch(statsRepositoryProvider);
  final resolver = await ref.watch(budgetPeriodResolverProvider.future);
  yield* repo.watchPeriodStats(resolver.current, resolver: resolver, today: () => resolver.today);
});

/// 6 batang total keluar per periode yang berakhir di periode berbulan kunci
/// argumen (lama → baru). `MonthTotal.month` = bulan kunci, `.period` = rentang.
final monthlyExpenseProvider = StreamProvider.autoDispose.family<List<MonthTotal>, DateTime>((ref, month) async* {
  final repo = ref.watch(statsRepositoryProvider);
  final resolver = await ref.watch(budgetPeriodResolverProvider.future);
  yield* repo.watchPeriodExpense(resolver.periodForMonth(month), resolver: resolver);
});

/// Rentang bulan kunci periode untuk pemilih tahun/bulan: dari periode
/// transaksi paling awal s.d. paling akhir, selalu memuat periode berjalan.
final statsRangeProvider = StreamProvider<StatsRange>((ref) async* {
  final repo = ref.watch(statsRepositoryProvider);
  final resolver = await ref.watch(budgetPeriodResolverProvider.future);
  yield* repo.watchRange(resolver: resolver).map((r) => r.including(resolver.current.month));
});
