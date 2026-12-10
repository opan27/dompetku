import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../bills_controller.dart';
import 'bill_card.dart';

/// Kartu "Jatuh tempo terdekat": maks [billsDueLimit] item dari tagihan
/// aktif, utang/piutang bertanggal, dan paylater yang masih berutang.
class DueSummaryCard extends ConsumerWidget {
  const DueSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(dueItemsProvider).valueOrNull;
    if (items == null) return const SizedBox.shrink();
    final today = ref.watch(todayProvider);
    final shown = items.take(billsDueLimit).toList();
    return BrutalBox(
      key: const Key('due-summary'),
      shadow: AppShadow.l,
      padding: const EdgeInsets.fromLTRB(AppSpace.xxl, AppSpace.xxl, AppSpace.xxl, AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: const Text('Jatuh tempo terdekat', style: AppText.cardTitle)),
          const SizedBox(height: AppSpace.sm),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpace.sm),
              child: Text('Belum ada yang jatuh tempo. Aman, santai dulu!', style: AppText.hint),
            )
          else
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const DashedDivider(),
              _DueRow(item: shown[i], today: today),
            ],
        ],
      ),
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.item, required this.today});

  final DueSource item;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final chip = billDueChip(item.dueDate, today);
    final amount = rupiah(item.amount);
    final icon = switch (item.kind) {
      DueKind.bill => BrutalIcons.bill,
      DueKind.debt => BrutalIcons.user,
      DueKind.paylater => BrutalIcons.wallet,
    };
    return Semantics(
      container: true,
      label: '${item.title}, $amount, ${chip.spoken}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Row(
          children: [
            BillIconBox(icon: icon, color: dueKindColor(item.kind)),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.title, style: AppText.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: AppSpace.xs),
                  Wrap(
                    spacing: AppSpace.md,
                    runSpacing: AppSpace.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      BrutalChip(label: chip.label, color: chip.color),
                      Text(amount, style: AppText.amountRow),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
