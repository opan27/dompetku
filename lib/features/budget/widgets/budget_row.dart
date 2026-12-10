import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../budget_controller.dart';

/// Satu budget di kartu bulan: nama + chip status, progress 18 (warna per
/// status), "Rp terpakai dari Rp limit", jatah per hari. Ketuk = atur limit.
class BudgetRow extends StatelessWidget {
  const BudgetRow({super.key, required this.usage, required this.overview, required this.onTap});

  final BudgetUsage usage;
  final BudgetOverview overview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = budgetStatusLook(usage);
    final name = usage.category.name;
    final used = budgetUsageLine(usage);
    final daily = budgetDailyLine(usage, overview);
    return Semantics(
      container: true,
      button: true,
      label: '$name, ${look.label}, $used. $daily',
      hint: 'Ketuk buat atur limit',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.minTouch),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Text(name, style: AppText.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: AppSpace.md),
                BrutalChip(label: look.label, color: look.chipColor, size: BrutalChipSize.tiny),
              ]),
              const SizedBox(height: AppSpace.sm),
              BrutalProgress(value: usage.progress, tone: look.tone),
              const SizedBox(height: AppSpace.sm),
              Text(used, style: AppText.meta),
              const SizedBox(height: AppSpace.xxs),
              Text(daily,
                  style: usage.overspent > 0 ? AppText.caption.copyWith(color: AppColors.redText) : AppText.caption),
            ],
          ),
        ),
      ),
    );
  }
}
