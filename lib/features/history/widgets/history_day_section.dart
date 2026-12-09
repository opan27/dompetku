import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../home/home_controller.dart' show HomeTxItem;
import '../history_controller.dart';

/// Satu hari: chip tanggal + total bersih, lalu kartu putih berisi [TxRow].
/// Baris bisa digeser ke kiri untuk hapus ([onDelete]) dan ditap untuk edit.
class HistoryDaySection extends StatelessWidget {
  const HistoryDaySection({
    super.key,
    required this.day,
    required this.hidden,
    required this.onTap,
    required this.onDelete,
  });

  final HistoryDay day;

  /// Nominal disamarkan (ikut setelan sembunyikan saldo).
  final bool hidden;
  final void Function(int id) onTap;
  final void Function(int id) onDelete;

  @override
  Widget build(BuildContext context) {
    final total = hidden ? hiddenRupiah : rupiah(day.net, sign: day.net != 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          label: '${day.label}, total ${hidden ? 'disembunyikan' : total}',
          excludeSemantics: true,
          child: Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: BrutalChip(label: day.label))),
            const SizedBox(width: AppSpace.md),
            Text(total, style: AppText.labelHeavy),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        BrutalBox(
          radius: AppRadius.card,
          border: AppStroke.thick,
          shadow: AppShadow.l,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl, vertical: AppSpace.xxs),
          clip: true,
          child: Column(children: [
            for (var i = 0; i < day.items.length; i++) _row(day.items[i], i < day.items.length - 1),
          ]),
        ),
      ],
    );
  }

  Widget _row(HomeTxItem it, bool divider) {
    return Dismissible(
      key: ValueKey('history-tx-${it.id}'),
      direction: DismissDirection.endToStart,
      background: const _DeleteBackground(),
      onDismissed: (_) => onDelete(it.id),
      // Geser tidak terjangkau pembaca layar → sediakan aksi "Hapus".
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Hapus'): () => onDelete(it.id),
        },
        child: TxRow(
          title: it.title,
          amount: it.amount,
          kind: it.kind,
          color: it.color,
          meta: it.meta,
          badge: it.badge,
          amountHidden: hidden,
          divider: divider,
          onTap: () => onTap(it.id),
        ),
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.red,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: AppSpace.section),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        BrutalIcon(BrutalIcons.trash, size: AppSize.iconChip),
        SizedBox(width: AppSpace.xs),
        Text('Hapus', style: AppText.labelHeavy),
      ]),
    );
  }
}
