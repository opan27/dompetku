import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../home/home_controller.dart' show HomeTxItem;
import '../../receipt/receipt_flow.dart' show showReceiptLinkedSnack;
import '../history_controller.dart';

/// Satu hari: chip tanggal + total bersih, lalu kartu putih berisi [TxRow].
/// Baris bisa digeser ke kiri untuk hapus (lewat dialog konfirmasi, lalu
/// [onDelete]) dan ditap untuk edit.
class HistoryDaySection extends StatelessWidget {
  const HistoryDaySection({
    super.key,
    required this.day,
    required this.hidden,
    required this.onTap,
    required this.onDelete,
    required this.onOpenReceipt,
    required this.onOpenDebts,
  });

  final HistoryDay day;

  /// Nominal disamarkan (ikut setelan sembunyikan saldo).
  final bool hidden;
  final void Function(int id) onTap;
  final void Function(int id) onDelete;

  /// Transaksi dari scan struk pintar → buka Detail Struk [receiptId].
  final void Function(int receiptId) onOpenReceipt;

  /// Mutasi utang manual → layar Utang.
  final VoidCallback onOpenDebts;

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
            for (var i = 0; i < day.items.length; i++)
              switch (day.items[i]) {
                HistoryTxItem(:final tx) => _row(context, tx, i < day.items.length - 1),
                final HistoryMovementItem m => _movementRow(m, i < day.items.length - 1),
              },
          ]),
        ),
      ],
    );
  }

  /// Baris netral utang/piutang: tidak bisa digeser-hapus (hapusnya lewat
  /// Utang/struk supaya cicilan & saldo tetap konsisten).
  Widget _movementRow(HistoryMovementItem m, bool divider) {
    return TxRow(
      key: ValueKey('history-move-${m.key}'),
      title: m.title,
      amount: m.amount,
      kind: m.inflow ? TxRowKind.neutralIn : TxRowKind.neutralOut,
      color: AppColors.lilac,
      meta: m.meta,
      amountHidden: hidden,
      divider: divider,
      receipt: m.receiptId != null,
      onTap: () => m.receiptId != null ? onOpenReceipt(m.receiptId!) : onOpenDebts(),
    );
  }

  Widget _row(BuildContext context, HomeTxItem it, bool divider) {
    return Dismissible(
      key: ValueKey('history-tx-${it.id}'),
      direction: DismissDirection.endToStart,
      background: const _DeleteBackground(),
      // Batal → baris kembali ke posisinya.
      confirmDismiss: (_) => _confirm(context, it),
      onDismissed: (_) => onDelete(it.id),
      // Geser tidak terjangkau pembaca layar → aksi "Hapus" lewat dialog yang sama.
      child: Semantics(
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Hapus'): () async {
            if (await _confirm(context, it)) onDelete(it.id);
          },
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
          receipt: it.receiptId != null,
          onTap: () => it.receiptId != null ? onOpenReceipt(it.receiptId!) : onTap(it.id),
        ),
      ),
    );
  }
}

/// Transaksi bagian dari struk tidak dihapus dari sini (total struk bisa
/// kacau): baris kembali + snackbar "Buka struk". Selain itu dialog hapus.
Future<bool> _confirm(BuildContext context, HomeTxItem it) async {
  final receiptId = it.receiptId;
  if (receiptId != null) {
    showReceiptLinkedSnack(context, receiptId);
    return false;
  }
  return confirmHistoryDelete(context);
}

/// Dialog "Hapus transaksi ini?" (Batal / Hapus). true = jadi hapus.
Future<bool> confirmHistoryDelete(BuildContext context) => showBrutalConfirm(
      context,
      title: 'Hapus transaksi ini?',
      message: 'Saldo dompet ikut balik. Masih bisa diurungkan sebentar kok.',
      confirmLabel: 'Hapus',
      danger: true,
    );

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
