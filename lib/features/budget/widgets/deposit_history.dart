import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/budget_providers.dart';
import '../goals_controller.dart';

/// "Riwayat setoran" satu target (di sheet Ubah target): tanggal, nominal,
/// "dari <dompet>" kalau potong saldo, dan tombol hapus per setoran (dengan
/// konfirmasi). Hapus setoran potong saldo = uang balik ke dompet asal.
class DepositHistory extends ConsumerStatefulWidget {
  const DepositHistory({super.key, required this.goal});

  final GoalProgress goal;

  @override
  ConsumerState<DepositHistory> createState() => _DepositHistoryState();
}

class _DepositHistoryState extends ConsumerState<DepositHistory> {
  /// Penjaga: satu penghapusan dalam satu waktu.
  bool _busy = false;

  Future<void> _delete(GoalDepositView d) async {
    final ok = await showBrutalConfirm(
      context,
      title: 'Hapus setoran ${rupiah(d.amount)}?',
      message: depositDeleteMessage(d, widget.goal.name),
      confirmLabel: 'Ya, hapus',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final message = await ref.read(goalsControllerProvider).deleteDeposit(d);
      if (mounted) showBrutalSnack(context, message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deposits = ref.watch(goalDepositViewsProvider(widget.goal.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: const Text('Riwayat setoran', style: AppText.cardTitle)),
        const SizedBox(height: AppSpace.md),
        deposits.when(
          loading: () => const SizedBox(height: AppSize.iconButton),
          error: (_, __) => const Text('Riwayat setoran gagal dimuat. Coba buka lagi ya.', style: AppText.caption),
          data: (list) => list.isEmpty
              ? const Text('Belum ada setoran. Nabung lewat tombol + Tabung di kartunya ya.', style: AppText.caption)
              : BrutalBox(
                  key: const Key('deposit-history'),
                  radius: AppRadius.card,
                  shadow: AppShadow.l,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const DashedDivider(),
                        _DepositRow(
                          key: ValueKey('deposit-${list[i].id}'),
                          deposit: list[i],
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

class _DepositRow extends StatelessWidget {
  const _DepositRow({super.key, required this.deposit, required this.onDelete});

  final GoalDepositView deposit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final d = deposit;
    final source = depositSourceLabel(d);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rupiah(d.amount), style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.line),
            Text(
              source == null ? goalDateLabel(d.date) : '${goalDateLabel(d.date)} · $source',
              style: AppText.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        BrutalIconButton(
          icon: const BrutalIcon(BrutalIcons.trash),
          label: depositDeleteLabel(d),
          onPressed: onDelete,
        ),
      ]),
    );
  }
}
