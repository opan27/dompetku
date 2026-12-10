import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../saved_controller.dart';

/// Kartu putih: status budget kategori (kalau ada) + streak 7 kotak.
class SavedProgressCard extends StatelessWidget {
  const SavedProgressCard({super.key, required this.budget, required this.streak});

  final SavedBudget? budget;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final b = budget;
    return BrutalBox(
      key: const Key('saved-progress'),
      shadow: AppShadow.lPlus,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (b != null) ...[
            _BudgetStatus(budget: b),
            const SizedBox(height: AppSpace.xl),
          ],
          StreakRow(streak: streak),
        ],
      ),
    );
  }
}

class _BudgetStatus extends StatelessWidget {
  const _BudgetStatus({required this.budget});

  final SavedBudget budget;

  @override
  Widget build(BuildContext context) {
    final b = budget;
    return Column(
      key: const Key('saved-budget'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(b.title, style: AppText.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: AppSpace.md),
            BrutalChip(label: b.chipLabel, color: b.chipColor),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        BrutalProgress(
          value: b.progress,
          tone: b.tone,
          height: AppSize.progressMedium,
          semanticLabel: '${b.title}, ${b.detail}',
        ),
      ],
    );
  }
}

/// "N hari beruntun" + 7 kotak: kotak terisi = hari beruntun (maks 7),
/// kotak terisi terakhir (hari terbaru) hijau, sisanya mint.
class StreakRow extends StatelessWidget {
  const StreakRow({super.key, required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    const days = AppSize.streakDays;
    final filled = math.min(math.max(streak, 0), days);
    final label = streak > 0 ? '$streak hari beruntun' : 'Yuk mulai beruntun';
    return Semantics(
      label: streak > 0 ? 'Streak $streak hari berturut-turut' : 'Belum ada streak',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              // Label maks separuh lebar (turun baris kalau perlu), sisanya kotak.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                child: Text(label,
                    key: const Key('saved-streak-label'),
                    style: AppText.tab,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Row(
                  children: [
                    for (var i = 0; i < days; i++) ...[
                      if (i > 0) const SizedBox(width: AppSpace.xs),
                      Expanded(
                        child: BrutalBox(
                          key: Key('streak-box-$i'),
                          height: AppSize.streakBox,
                          radius: AppRadius.streakBox,
                          border: AppStroke.thin,
                          shadow: AppShadow.none,
                          padding: EdgeInsets.zero,
                          color: i >= filled ? AppColors.surface : (i == filled - 1 ? AppColors.green : AppColors.mint),
                          child: const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
