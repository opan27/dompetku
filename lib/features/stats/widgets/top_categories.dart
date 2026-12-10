import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/stats_providers.dart';
import '../stats_controller.dart';

/// "Paling banyak buat": maks 5 kategori teratas bulan terpilih, progress
/// relatif ke kategori terbesar + nominal.
class TopCategories extends StatelessWidget {
  const TopCategories({super.key, required this.data});

  final StatsData data;

  @override
  Widget build(BuildContext context) {
    final cats = statsTopCategories(data, max: AppSize.statsTopCategories);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: const Text('Paling banyak buat', style: AppText.section)),
        const SizedBox(height: AppSpace.xl),
        if (cats.isEmpty)
          Text('Belum ada pengeluaran di ${statsMonthName(data.month)}.', style: AppText.caption)
        else
          for (var i = 0; i < cats.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xl),
            _CategoryBar(stat: cats[i], color: AppPalette.statsRank[i % AppPalette.statsRank.length]),
          ],
      ],
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.stat, required this.color});

  final CategoryStat stat;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final name = statsCategoryName(stat);
    final amount = rupiah(stat.total);
    return MergeSemantics(
      child: Column(
        key: Key('stats-cat-$name'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: AppText.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: AppSpace.md),
              Text(amount, style: AppText.labelLarge),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          BrutalProgress(
            value: stat.barPercent / 100,
            color: color,
            height: AppSize.statsProgress,
            background: AppColors.surface,
            semanticLabel: '${stat.percent}% dari total keluar',
          ),
        ],
      ),
    );
  }
}
