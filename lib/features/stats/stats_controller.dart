import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/utils/format.dart';
import '../../data/providers.dart';
import '../../data/stats_providers.dart';

/// Bulan kunci periode yang dipilih user di Statistik (bulan ±1 = periode
/// sebelumnya/berikutnya). `null` = belum memilih, ikut periode berjalan
/// (ganti sendiri saat periode baru mulai).
class StatsSelectionNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  /// Pilih bulan (dari batang grafik atau chip bulan).
  void select(DateTime month) => state = startOfMonth(month);

  DateTime _currentKeyMonth() =>
      ref.read(currentPeriodProvider).valueOrNull?.month ?? startOfMonth(ref.read(todayProvider));

  /// Pilih tahun: bulan yang sama di tahun itu kalau ada datanya, kalau tidak
  /// bulan terdekat dalam [range].
  void selectYear(int year, StatsRange range) {
    final current = state ?? _currentKeyMonth();
    state = monthForYear(year, current, range);
  }
}

/// Bulan kunci periode berjalan (cadangan: bulan kalender hari ini).
DateTime _currentKeyMonthOf(Ref ref) =>
    ref.watch(currentPeriodProvider).valueOrNull?.month ?? startOfMonth(ref.watch(todayProvider));

final statsSelectionProvider = NotifierProvider<StatsSelectionNotifier, DateTime?>(StatsSelectionNotifier.new);

/// Bulan kunci terpilih efektif (awal bulan); default bulan kunci periode
/// berjalan (mis. 29 Des setelah gajian 28 Des → Januari). Selama periode
/// belum terbaca pakai bulan kalender hari ini.
final statsMonthProvider =
    Provider<DateTime>((ref) => ref.watch(statsSelectionProvider) ?? _currentKeyMonthOf(ref));

/// Label periode data terpilih, mis. "Periode 28 Nov – 30 Des" (tahun
/// ditulis kalau periodenya bukan tahun ini).
String statsPeriodLabel(StatsData d, DateTime today) => d.period.labelFor(today);

/// Akhir jendela grafik 6 batang. Tap batang hanya memindah sorotan; jendela
/// baru bergeser kalau bulan terpilih ada di luar 6 batang yang sedang tampil
/// (mis. dipilih lewat chip bulan/tahun) — lalu berakhir di bulan itu.
class StatsWindowNotifier extends Notifier<DateTime> {
  DateTime? _end;

  @override
  DateTime build() => _end = statsWindowEnd(ref.watch(statsMonthProvider), _end);
}

final statsWindowEndProvider = NotifierProvider<StatsWindowNotifier, DateTime>(StatsWindowNotifier.new);

/// Akhir jendela baru untuk bulan terpilih [selected] bila jendela sekarang
/// berakhir di [end] (null = belum ada jendela).
DateTime statsWindowEnd(DateTime selected, DateTime? end) {
  if (end == null) return selected;
  final start = DateTime(end.year, end.month - StatsRepository.barMonths + 1);
  return selected.isBefore(start) || selected.isAfter(end) ? selected : end;
}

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

/// Isi chip perbandingan dengan periode lalu. [trend]: 1 naik (▲), -1 turun
/// (▼), 0 tanpa panah. `null` = chip disembunyikan.
typedef StatsDelta = ({String label, int trend});

/// Chip naik/turun vs periode lalu (label bulan kuncinya, mis. "Nov").
/// Periode lalu kosong: "periode pertama" kalau [firstMonth] (periode
/// transaksi paling awal) dan ada pengeluaran, selain itu disembunyikan.
StatsDelta? statsDelta(StatsData d, {required bool firstMonth}) {
  final pct = d.deltaPercent;
  final prev = statsMonthShort(DateTime(d.month.year, d.month.month - 1));
  if (pct == null) return firstMonth && d.expense > 0 ? (label: 'periode pertama', trend: 0) : null;
  if (pct > 0) return (label: '$pct% dari $prev', trend: 1);
  if (pct < 0) return (label: '${-pct}% dari $prev', trend: -1);
  return (label: 'sama kayak $prev', trend: 0);
}

/// Grafik 6 bulan kosong (belum ada pengeluaran sama sekali di [bars]).
bool statsIsEmpty(List<MonthTotal> bars) => bars.every((b) => b.expense <= 0);

/// Kategori teratas yang ditampilkan (maks [max], sudah urut terbesar).
List<CategoryStat> statsTopCategories(StatsData d, {int max = 5}) => d.categories.take(max).toList();

/// Kalimat balon Dompi: insight otomatis, atau sapaan cadangan.
String statsInsightText(StatsData d) {
  final lines = statsInsightMessages(d.insight);
  if (lines.isNotEmpty) return lines.join('\n');
  if (d.expense == 0) return 'Periode ${statsMonthName(d.month)} belum ada pengeluaran. Hemat banget!';
  return 'Belum ada pola yang mencolok. Lanjut catat terus, ya!';
}

/// Nama kategori di statistik (`null` = transaksi tanpa kategori).
String statsCategoryName(CategoryStat c) => c.category?.name ?? 'Tanpa kategori';
