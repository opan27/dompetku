// Provider layar Statistik (T-20). UI cukup impor file ini; semua data
// realtime (ikut berubah setelah transaksi/kategori disimpan).
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'repositories/stats_repository.dart';

export 'repositories/stats_repository.dart';

final statsRepositoryProvider = Provider((ref) => StatsRepository(ref.watch(dbProvider)));

/// Data lengkap Statistik untuk satu bulan: total keluar, delta %, 6 batang,
/// kategori (urut terbesar), insight. Argumen: awal bulan, mis.
/// `DateTime(2026, 3)` (tanggal/jam lain dinormalisasi ke awal bulan).
/// Ikut [todayProvider] (insight hari paling boros di bulan berjalan).
/// autoDispose: stream bulan yang tak lagi ditonton langsung ditutup.
final statsProvider = StreamProvider.autoDispose.family<StatsData, DateTime>((ref, month) {
  final today = ref.watch(todayProvider);
  return ref.watch(statsRepositoryProvider).watchStats(startOfMonth(month), today: () => today);
});

/// Statistik bulan berjalan (ikut [todayProvider]).
final currentStatsProvider = StreamProvider<StatsData>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(statsRepositoryProvider).watchStats(startOfMonth(today), today: () => today);
});

/// 6 batang total keluar yang berakhir di bulan argumen (lama → baru).
final monthlyExpenseProvider = StreamProvider.autoDispose.family<List<MonthTotal>, DateTime>(
    (ref, month) => ref.watch(statsRepositoryProvider).watchMonthlyExpense(startOfMonth(month)));

/// Rentang bulan untuk pemilih tahun/bulan: dari transaksi paling awal s.d.
/// paling akhir, selalu memuat bulan berjalan (jadi tidak pernah kosong).
final statsRangeProvider = StreamProvider<StatsRange>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(statsRepositoryProvider).watchRange().map((r) => r.including(today));
});
