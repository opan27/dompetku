import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/utils/format.dart';
import '../../data/providers.dart';
import '../../data/stats_providers.dart';

/// Bulan yang dipilih user di Statistik. `null` = belum memilih, ikut bulan
/// berjalan (ganti sendiri saat tengah malam pindah bulan).
class StatsSelectionNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  /// Pilih bulan (dari batang grafik atau chip bulan).
  void select(DateTime month) => state = startOfMonth(month);

  /// Pilih tahun: bulan yang sama di tahun itu kalau ada datanya, kalau tidak
  /// bulan terdekat dalam [range].
  void selectYear(int year, StatsRange range) {
    final current = state ?? startOfMonth(ref.read(todayProvider));
    state = monthForYear(year, current, range);
  }
}

final statsSelectionProvider = NotifierProvider<StatsSelectionNotifier, DateTime?>(StatsSelectionNotifier.new);

/// Bulan terpilih efektif (awal bulan); default bulan berjalan.
final statsMonthProvider =
    Provider<DateTime>((ref) => ref.watch(statsSelectionProvider) ?? startOfMonth(ref.watch(todayProvider)));

/// Bulan di [year] yang paling dekat dengan bulan [current] dalam [range].
DateTime monthForYear(int year, DateTime current, StatsRange range) {
  final months = range.monthsOf(year);
  if (months.isEmpty) return startOfMonth(current);
  final same = DateTime(year, current.month);
  if (months.contains(same)) return same;
  return same.isBefore(months.first) ? months.first : months.last;
}

/// "Desember".
String statsMonthName(DateTime m) => DateFormat('MMMM', 'id').format(m);

/// "Des".
String statsMonthShort(DateTime m) => DateFormat('MMM', 'id').format(m);

/// Label tooltip/semantics batang: "Juli: Rp 1.200.000".
String statsBarLabel(MonthTotal b) => '${statsMonthName(b.month)}: ${rupiah(b.expense)}';

/// Isi chip perbandingan dengan bulan lalu. [trend]: 1 naik (▲), -1 turun
/// (▼), 0 tanpa panah. `null` = chip disembunyikan.
typedef StatsDelta = ({String label, int trend});

/// Chip naik/turun vs bulan lalu. Bulan lalu kosong: "bulan pertama" kalau
/// [firstMonth] (bulan transaksi paling awal) dan ada pengeluaran, selain itu
/// disembunyikan.
StatsDelta? statsDelta(StatsData d, {required bool firstMonth}) {
  final pct = d.deltaPercent;
  final prev = statsMonthShort(DateTime(d.month.year, d.month.month - 1));
  if (pct == null) return firstMonth && d.expense > 0 ? (label: 'bulan pertama', trend: 0) : null;
  if (pct > 0) return (label: '$pct% dari $prev', trend: 1);
  if (pct < 0) return (label: '${-pct}% dari $prev', trend: -1);
  return (label: 'sama kayak $prev', trend: 0);
}

/// Grafik 6 bulan kosong (belum ada pengeluaran sama sekali di rentang ini).
bool statsIsEmpty(StatsData d) => d.maxBar == 0;

/// Kategori teratas yang ditampilkan (maks [max], sudah urut terbesar).
List<CategoryStat> statsTopCategories(StatsData d, {int max = 5}) => d.categories.take(max).toList();

/// Kalimat balon Dompi: insight otomatis, atau sapaan cadangan.
String statsInsightText(StatsData d) {
  final lines = statsInsightMessages(d.insight);
  if (lines.isNotEmpty) return lines.join('\n');
  if (d.expense == 0) return 'Bulan ${statsMonthName(d.month)} belum ada pengeluaran. Hemat banget!';
  return 'Belum ada pola yang mencolok. Lanjut catat terus, ya!';
}

/// Nama kategori di statistik (`null` = transaksi tanpa kategori).
String statsCategoryName(CategoryStat c) => c.category?.name ?? 'Tanpa kategori';
