import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';

/// Label pilihan "bukan dari dompet" (perilaku lama: saldo tidak berubah).
const debtNoWalletLabel = 'Tidak dari dompet';

/// Pilihan dompet untuk utang/piutang atau cicilan: chip "Tidak dari
/// dompet" + dompet aktif (+ dompet [keepId] walau sudah diarsipkan).
/// Dibungkus [Wrap] supaya semua pilihan terlihat tanpa geser.
class DebtWalletChoice extends ConsumerWidget {
  const DebtWalletChoice({
    super.key,
    required this.label,
    required this.selectedId,
    required this.onPick,
    this.keepId,
    this.enabled = true,
  });

  /// Mis. "Uang keluar dari dompet".
  final String label;
  final int? selectedId;
  final ValueChanged<int?> onPick;
  final int? keepId;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets =
        ref.watch(walletChoicesProvider((from: keepId, to: null))).valueOrNull ?? const <WalletWithBalance>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          BrutalChip(
            key: const Key('debt-wallet-none'),
            label: debtNoWalletLabel,
            selected: selectedId == null,
            // onTap tetap ada saat nonaktif supaya tanda terpilih tidak hilang.
            onTap: () => enabled ? onPick(null) : null,
          ),
          for (final w in wallets)
            BrutalChip(
              key: Key('debt-wallet-${w.id}'),
              label: w.name,
              selected: w.id == selectedId,
              onTap: () => enabled ? onPick(w.id) : null,
            ),
        ]),
      ],
    );
  }
}
