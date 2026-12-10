import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';

/// Dua kartu ringkasan: mint "Orang utang ke kamu" & peach "Kamu utang"
/// (sisa yang belum lunas).
class DebtSummaryCards extends ConsumerWidget {
  const DebtSummaryCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(debtSummaryProvider).valueOrNull;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _SummaryCard(label: 'Orang utang ke kamu', amount: s?.theyOweMe, color: AppColors.mint)),
          const SizedBox(width: AppSpace.xl),
          Expanded(child: _SummaryCard(label: 'Kamu utang', amount: s?.iOwe, color: AppColors.peach)),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.amount, required this.color});

  final String label;
  final int? amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = amount == null ? '…' : rupiah(amount!);
    return Semantics(
      container: true,
      label: '$label ${amount == null ? 'sedang dihitung' : text}',
      excludeSemantics: true,
      child: BrutalBox(
        color: color,
        radius: AppRadius.card,
        shadow: AppShadow.l,
        padding: const EdgeInsets.all(AppSpace.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppText.tileLabel),
            const SizedBox(height: AppSpace.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(text, style: AppText.title, maxLines: 1),
            ),
          ],
        ),
      ),
    );
  }
}
