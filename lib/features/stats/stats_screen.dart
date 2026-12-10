import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../data/providers.dart' show todayProvider;
import '../../data/stats_providers.dart';
import 'stats_controller.dart';
import 'widgets/bar_chart.dart';
import 'widgets/month_chips.dart';
import 'widgets/stats_header.dart';
import 'widgets/stats_insight.dart';
import 'widgets/summary_card.dart';
import 'widgets/top_categories.dart';

/// Statistik (PRD §6.6, docs/design/04-statistik.html): pilih tahun/bulan
/// kunci periode, total keluar periode + label periode + perbandingan periode
/// lalu, grafik 6 periode, kategori teratas, dan insight Dompi. Semua data
/// realtime dari provider T-20/T-37.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  /// Data terakhir yang sudah masuk; dipakai selama stream bulan baru masih
  /// memuat supaya layar tidak berkedip saat ganti bulan.
  StatsData? _last;

  /// Batang jendela terakhir yang sudah masuk (alasan sama dengan [_last]).
  List<MonthTotal>? _lastBars;

  /// Konten selebar layar dikurangi padding 24 kiri-kanan.
  static Widget _pad(Widget child) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH), child: child);

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(statsMonthProvider);
    final today = ref.watch(todayProvider);
    final range = ref.watch(statsRangeProvider).valueOrNull ?? StatsRange(first: month, last: month);
    final async = ref.watch(statsProvider(month));
    final d = _last = async.valueOrNull ?? _last;
    // Batang: jendela 6 bulan sendiri (tap batang tidak menggeser jendela).
    final windowEnd = ref.watch(statsWindowEndProvider);
    final bars = _lastBars = ref.watch(monthlyExpenseProvider(windowEnd)).valueOrNull ?? _lastBars ?? d?.bars;
    final select = ref.read(statsSelectionProvider.notifier).select;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('stats-list'),
          padding: EdgeInsets.only(top: AppSpace.screen.top, bottom: AppSpace.screen.bottom),
          children: [
            _pad(StatsHeader(range: range)),
            const SizedBox(height: AppSpace.md),
            MonthChips(range: range),
            const SizedBox(height: AppSpace.md),
            _pad(StatsSummaryCard(
              month: d?.month ?? month,
              data: d,
              firstMonth: range.first == d?.month,
              periodLabel: d == null ? null : statsPeriodLabel(d, today),
            )),
            const SizedBox(height: AppSpace.section),
            if (d != null)
              ..._body(d, bars ?? d.bars, month, select)
            else if (async.hasError)
              _pad(const Text('Statistik gagal dimuat. Coba buka lagi, ya.', style: AppText.caption)),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(StatsData d, List<MonthTotal> bars, DateTime month, ValueChanged<DateTime> select) {
    if (statsIsEmpty(bars)) return [_pad(const StatsEmpty())];
    return [
      _pad(StatsBarChart(bars: bars, selected: month, onPick: select)),
      const SizedBox(height: AppSpace.section + AppSpace.xs),
      _pad(TopCategories(data: d)),
      const SizedBox(height: AppSpace.xl),
      _pad(StatsDompiBubble(text: statsInsightText(d))),
    ];
  }
}
