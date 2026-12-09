import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';
import 'wallet_flows.dart';

/// Kartu dompet aktif bertumpuk (gap 16). Tap kartu → terangkat + aksi
/// Top up / Transfer / Riwayat, dan tautan "Atur dompet" di bawahnya.
class WalletList extends ConsumerWidget {
  const WalletList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletsProvider).valueOrNull;
    if (wallets == null) return const SizedBox.shrink();
    if (wallets.isEmpty) return const _EmptyWallets();
    final hidden = ref.watch(walletsHiddenProvider);
    final selected = ref.watch(selectedWalletIdProvider);
    final controller = ref.read(walletsControllerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in wallets.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.section),
          WalletCard(
            key: ValueKey('wallet-${w.id}'),
            name: w.name,
            kindLabel: walletKindLabel(w.wallet.kind),
            balance: w.balance,
            balanceHidden: hidden,
            color: colorFromHex(w.wallet.color),
            selected: w.id == selected,
            onTap: () => controller.toggleSelection(w.id),
            onTopUp: () => context.push(walletTopUpLocation(w.id)),
            onTransfer: () => context.push(walletTransferLocation(w.id)),
            onHistory: () => context.push(walletHistoryLocation(w.id)),
          ),
          if (w.id == selected)
            Align(
              alignment: Alignment.centerRight,
              child: BrutalLink(
                label: 'Atur dompet',
                semanticLabel: 'Atur dompet ${w.name}',
                onTap: () => openWalletForm(context, wallet: w),
              ),
            ),
        ],
      ],
    );
  }
}

class _EmptyWallets extends StatelessWidget {
  const _EmptyWallets();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        DompiMascot(size: AppSize.dompiSmall),
        SizedBox(width: AppSpace.xl),
        Expanded(child: SpeechBubble(text: 'Belum ada dompet aktif. Tambah satu dulu yuk!')),
      ],
    );
  }
}
