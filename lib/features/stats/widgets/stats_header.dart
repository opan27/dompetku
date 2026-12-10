import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/stats_providers.dart';
import '../stats_controller.dart';

/// Judul "Statistik" + chip tahun di kanan. Kalau data lebih dari satu tahun,
/// chip bisa ditekan untuk memilih tahun lewat bottom sheet.
class StatsHeader extends ConsumerWidget {
  const StatsHeader({super.key, required this.range});

  final StatsRange range;

  Future<void> _pickYear(BuildContext context, WidgetRef ref, int current) async {
    final year = await showBrutalSheet<int>(
      context,
      (sheet) => BrutalSheet(
        title: 'Pilih tahun',
        children: [
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              for (final y in range.years.reversed)
                BrutalChip(label: '$y', selected: y == current, onTap: () => Navigator.of(sheet).pop(y)),
            ],
          ),
        ],
      ),
    );
    if (year != null) ref.read(statsSelectionProvider.notifier).selectYear(year, range);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(statsMonthProvider).year;
    final text = Text('$year', style: AppText.label);
    final Widget chip = range.years.length > 1
        ? BrutalPressable(
            key: const Key('stats-year'),
            onPressed: () => _pickYear(context, ref, year),
            radius: AppRadius.pill,
            alignment: null,
            padding: AppSpace.statsYearChip,
            semanticLabel: 'Tahun $year, ganti tahun',
            tooltip: 'Ganti tahun',
            child: text,
          )
        : Semantics(
            label: 'Tahun $year',
            excludeSemantics: true,
            child: BrutalBox(
              key: const Key('stats-year'),
              radius: AppRadius.pill,
              border: AppStroke.medium,
              shadow: AppShadow.m,
              padding: AppSpace.statsYearChip,
              child: text,
            ),
          );
    return BrutalScreenHeader(title: 'Statistik', showBack: false, trailing: chip);
  }
}
