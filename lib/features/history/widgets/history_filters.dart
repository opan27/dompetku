import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../history_controller.dart';

/// Chip Semua / Keluar / Masuk / Auto + chip dompet aktif (tap = lepas filter).
class HistoryFilters extends ConsumerWidget {
  const HistoryFilters({super.key, required this.walletArg});

  final int? walletArg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chip = ref.watch(historyControllerProvider(walletArg).select((s) => s.chip));
    final walletName = ref.watch(historyWalletNameProvider(walletArg));
    final c = ref.read(historyControllerProvider(walletArg).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wrap: di layar sempit chip turun baris, tidak tersembunyi.
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final f in HistoryChip.values)
            BrutalChip(label: f.label, selected: f == chip, onTap: () => c.setChip(f)),
        ]),
        if (walletName != null) ...[
          const SizedBox(height: AppSpace.lg),
          Semantics(
            button: true,
            label: 'Filter dompet $walletName. Ketuk untuk tampilkan semua dompet',
            excludeSemantics: true,
            onTap: c.clearWallet,
            child: BrutalChip(
              key: const Key('history-wallet-chip'),
              label: 'Dompet: $walletName',
              color: AppColors.sky,
              shadow: AppShadow.s,
              icon: const BrutalIcon(BrutalIcons.close, size: AppSize.iconChip),
              onTap: c.clearWallet,
            ),
          ),
        ],
      ],
    );
  }
}
