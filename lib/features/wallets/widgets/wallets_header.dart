import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';

/// Header Dompet: tombol kembali + judul + chip kuning total saldo dompet
/// aktif NON-paylater (PRD §5), dan chip peach "Utang paylater" di bawahnya
/// kalau ada utang paylater. Disamarkan kalau saldo disembunyikan.
class WalletsHeader extends ConsumerWidget {
  const WalletsHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(walletsHiddenProvider);
    final total = ref.watch(totalBalanceProvider).valueOrNull;
    final debt = ref.watch(balanceSummaryProvider).valueOrNull?.paylaterDebt ?? 0;
    final text = hidden || total == null ? hiddenRupiah : rupiah(total);
    final spoken = hidden ? 'disembunyikan' : (total == null ? 'sedang dihitung' : rupiah(total));
    final header = BrutalScreenHeader(
      title: 'Dompet',
      trailing: _HeaderChip(text: text, spoken: 'Total saldo $spoken', color: AppColors.yellow),
    );
    if (debt <= 0) return header;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: AppSpace.md),
        Align(
          alignment: Alignment.centerRight,
          child: _HeaderChip(
            key: const Key('wallets-paylater-debt'),
            text: 'Utang paylater ${hidden ? hiddenRupiah : rupiah(debt)}',
            spoken: 'Utang paylater ${hidden ? 'disembunyikan' : rupiah(debt)}',
            color: AppColors.peach,
            small: true,
          ),
        ),
      ],
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({super.key, required this.text, required this.spoken, required this.color, this.small = false});

  final String text;
  final String spoken;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: small ? double.infinity : AppSize.chipMaxWidth),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: BrutalChip(label: text, color: color, size: small ? BrutalChipSize.small : BrutalChipSize.large),
        ),
      ),
    );
  }
}
