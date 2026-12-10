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
          if (w.isPaylater)
            _PaylaterCard(wallet: w, hidden: hidden, selected: w.id == selected)
          else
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

/// Kartu paylater: nominal = utang (saldo minus bukan peringatan, PRD §5),
/// sisa limit & jatuh tempo di bawahnya; aksi Bayar tagihan / Riwayat.
class _PaylaterCard extends ConsumerWidget {
  const _PaylaterCard({required this.wallet, required this.hidden, required this.selected});

  final WalletWithBalance wallet;
  final bool hidden;
  final bool selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = wallet;
    final details = paylaterDetails(w, hidden: hidden);
    final debt = hidden ? 'disembunyikan' : rupiah(w.debt);
    return WalletCard(
      key: ValueKey('wallet-${w.id}'),
      name: w.name,
      kindLabel: walletKindLabel(w.wallet.kind),
      balance: w.debt,
      balanceHidden: hidden,
      balanceCaption: 'Utang',
      details: details,
      color: colorFromHex(w.wallet.color),
      selected: selected,
      semanticLabel: [
        'Dompet ${w.name}, Paylater, utang $debt',
        for (final d in details) d.replaceAll(hiddenRupiah, 'disembunyikan'),
      ].join(', '),
      onTap: () => ref.read(walletsControllerProvider).toggleSelection(w.id),
      actions: [
        WalletCardAction('Bayar tagihan', () => context.push(walletPayBillLocation(w.id))),
        WalletCardAction('Riwayat', () => context.push(walletHistoryLocation(w.id)), dark: true),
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
