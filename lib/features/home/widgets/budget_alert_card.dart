import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../home_controller.dart';

/// Kartu peringatan budget: kategori dengan status terburuk (hati-hati/jebol),
/// chip status, progress strip, Dompi panik + kalimat saran (sisa per hari).
/// Tidak tampil kalau semua budget aman.
class BudgetAlertCard extends ConsumerWidget {
  const BudgetAlertCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alert = ref.watch(homeBudgetAlertProvider);
    if (alert == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      child: BrutalBox(
        radius: AppRadius.card,
        border: AppStroke.thick,
        shadow: AppShadow.l,
        padding: const EdgeInsets.all(AppSpace.card),
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(alert.title, style: AppText.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: AppSpace.md),
              BrutalChip(label: alert.chipLabel, color: alert.chipColor),
            ]),
            const SizedBox(height: AppSpace.lg),
            BrutalProgress(
              value: alert.progress,
              tone: alert.tone,
              striped: true,
              height: AppSize.progressAlert,
              semanticLabel: '${alert.title} terpakai',
            ),
            const SizedBox(height: AppSpace.lg),
            Row(children: [
              const DompiMascot(mood: DompiMood.panic, size: AppSize.dompiMini, excludeFromSemantics: true),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Text(alert.advice, style: AppText.hint)),
            ]),
          ],
        ),
      ),
    );
  }
}
