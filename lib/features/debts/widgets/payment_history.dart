import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../debts_controller.dart';
import 'debt_flows.dart';

/// "Riwayat cicilan" satu utang (di sheet detail): tombol "Catat cicilan"
/// selama belum lunas, lalu daftar cicilan terbaru dulu dengan tombol hapus
/// (snackbar "Urungkan" tampil di atas sheet).
class PaymentHistory extends ConsumerStatefulWidget {
  const PaymentHistory({super.key, required this.debtId});

  final int debtId;

  @override
  ConsumerState<PaymentHistory> createState() => _PaymentHistoryState();
}

class _PaymentHistoryState extends ConsumerState<PaymentHistory> {
  /// Penjaga: satu penghapusan dalam satu waktu.
  bool _busy = false;

  Future<void> _delete(DebtPayment p) async {
    setState(() => _busy = true);
    try {
      await deleteDebtPayment(context, ref, p);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final debt = ref.watch(debtViewProvider(widget.debtId)).valueOrNull;
    final payments = ref.watch(debtPaymentListProvider(widget.debtId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: const Text('Riwayat cicilan', style: AppText.cardTitle)),
        const SizedBox(height: AppSpace.md),
        if (debt != null && !debt.isPaid) ...[
          BrutalButton(
            label: 'Catat cicilan',
            semanticLabel: 'Catat cicilan ${debt.debt.person}',
            variant: BrutalButtonVariant.yellow,
            size: BrutalButtonSize.small,
            onPressed: () => openPaymentSheet(context, debt),
          ),
          const SizedBox(height: AppSpace.xl),
        ],
        payments.when(
          loading: () => const SizedBox(height: AppSize.iconButton),
          error: (_, __) => const Text('Riwayat cicilan gagal dimuat. Coba buka lagi ya.', style: AppText.caption),
          data: (list) => list.isEmpty
              ? const Text('Belum ada cicilan.', style: AppText.caption)
              : BrutalBox(
                  key: const Key('payment-history'),
                  radius: AppRadius.card,
                  shadow: AppShadow.l,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const DashedDivider(),
                        _PaymentRow(
                          key: ValueKey('payment-${list[i].id}'),
                          payment: list[i],
                          onDelete: _busy ? null : () => _delete(list[i]),
                        ),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({super.key, required this.payment, required this.onDelete});

  final DebtPayment payment;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final date = debtDateLabel(p.date);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rupiah(p.amount), style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.line),
            Text(date, style: AppText.caption),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        BrutalIconButton(
          icon: const BrutalIcon(BrutalIcons.trash),
          label: 'Hapus cicilan ${rupiah(p.amount)} tanggal $date',
          onPressed: onDelete,
        ),
      ]),
    );
  }
}
