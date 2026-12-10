import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../goals_controller.dart';

/// Kartu satu target: nama + %, progress bergaris hijau 22, "Rp terkumpul /
/// Rp target", tenggat & sisa hari, tombol "Ubah" dan "+ Tabung".
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.goal,
    required this.today,
    required this.color,
    required this.onDeposit,
    required this.onEdit,
  });

  final GoalProgress goal;
  final DateTime today;
  final Color color;
  final VoidCallback onDeposit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final overdue = g.isOverdue(today);
    return BrutalBox(
      color: color,
      radius: AppRadius.cardLarge,
      shadow: AppShadow.lPlus,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(g.name, style: AppText.section, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Text('${g.percent}%', style: AppText.goalPercent),
          ]),
          const SizedBox(height: AppSpace.lg),
          BrutalProgress(
            value: g.progress,
            striped: true,
            height: AppSize.progressLarge,
            background: AppColors.surface,
            semanticLabel: 'Tabungan ${g.name}',
          ),
          const SizedBox(height: AppSpace.lg),
          Text(goalAmountLine(g), style: AppText.label),
          const SizedBox(height: AppSpace.xxs),
          Text(
            goalDeadlineLabel(g, today),
            style: overdue ? AppText.caption.copyWith(color: AppColors.redText) : AppText.caption,
          ),
          const SizedBox(height: AppSpace.lg),
          // Wrap: di layar sempit/teks besar tombol turun ke baris baru, tidak overflow.
          Wrap(alignment: WrapAlignment.end, spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
            // IntrinsicWidth: tombol selebar isinya (bukan selebar baris).
            IntrinsicWidth(
                child: BrutalButton(
              label: 'Ubah',
              semanticLabel: 'Ubah target ${g.name}',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.small,
              expand: false,
              onPressed: onEdit,
            )),
            IntrinsicWidth(
                child: BrutalButton(
              label: '+ Tabung',
              semanticLabel: 'Tabung ke ${g.name}',
              variant: BrutalButtonVariant.yellow,
              size: BrutalButtonSize.small,
              expand: false,
              onPressed: onDeposit,
            )),
          ]),
        ],
      ),
    );
  }
}
