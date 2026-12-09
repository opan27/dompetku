import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';
import 'wallet_flows.dart';

/// Bagian "Diarsipkan" yang bisa dibuka-tutup. Tidak tampil kalau arsip kosong.
/// Dompet arsip tidak ikut total saldo (PRD §5).
class ArchivedSection extends ConsumerWidget {
  const ArchivedSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final archived = ref.watch(archivedWalletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    if (archived.isEmpty) return const SizedBox.shrink();
    final open = ref.watch(archivedExpandedProvider);
    final hidden = ref.watch(walletsHiddenProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.huge),
        BrutalPressable(
          onPressed: () => ref.read(archivedExpandedProvider.notifier).state = !open,
          height: AppSize.buttonSecondary,
          radius: AppRadius.tile,
          shadow: AppShadow.s,
          padding: AppSpace.field,
          semanticLabel: 'Diarsipkan, ${archived.length} dompet, ${open ? 'tutup' : 'buka'}',
          child: Row(children: [
            Expanded(child: Text('Diarsipkan (${archived.length})', style: AppText.titleSmall)),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: AppDuration.select,
              child: const BrutalIcon(BrutalIcons.chevronDown),
            ),
          ]),
        ),
        if (open)
          for (final w in archived) ...[
            const SizedBox(height: AppSpace.xl),
            _ArchivedTile(wallet: w, hidden: hidden),
          ],
      ],
    );
  }
}

class _ArchivedTile extends ConsumerWidget {
  const _ArchivedTile({required this.wallet, required this.hidden});

  final WalletWithBalance wallet;
  final bool hidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = wallet.wallet;
    final balance = hidden ? hiddenRupiah : rupiah(wallet.balance);
    Future<void> run(Future<String?> Function() action) async {
      final message = await action();
      if (message != null && context.mounted) showBrutalSnack(context, message);
    }

    return BrutalBox(
      key: ValueKey('archived-${w.id}'),
      color: colorFromHex(w.color),
      radius: AppRadius.card,
      border: AppStroke.medium,
      shadow: AppShadow.s,
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: 'Dompet ${w.name} diarsipkan, ${walletKindLabel(w.kind)}, saldo ${hidden ? 'disembunyikan' : balance}',
            excludeSemantics: true,
            child: Row(children: [
              Expanded(
                child: Text(w.name, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: AppSpace.md),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(balance, style: AppText.amountRow),
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpace.lg),
          Row(children: [
            Expanded(
              child: BrutalButton(
                label: 'Buka arsip',
                semanticLabel: 'Buka arsip ${w.name}',
                variant: BrutalButtonVariant.white,
                size: BrutalButtonSize.small,
                onPressed: () => run(() => setWalletArchived(ref, w, false)),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            BrutalIconButton(
              icon: const BrutalIcon(BrutalIcons.trash),
              label: 'Hapus ${w.name}',
              onPressed: () => run(() => deleteWalletFlow(context, ref, w)),
            ),
          ]),
        ],
      ),
    );
  }
}
