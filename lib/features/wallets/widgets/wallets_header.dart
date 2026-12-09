import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';

/// Header Dompet: tombol kembali + judul + chip kuning total saldo dompet aktif
/// (disamarkan kalau saldo disembunyikan).
class WalletsHeader extends ConsumerWidget {
  const WalletsHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(walletsHiddenProvider);
    final total = ref.watch(totalBalanceProvider).valueOrNull;
    final text = hidden || total == null ? hiddenRupiah : rupiah(total);
    final spoken = hidden ? 'disembunyikan' : (total == null ? 'sedang dihitung' : rupiah(total));
    return BrutalScreenHeader(
      title: 'Dompet',
      trailing: Semantics(
        container: true,
        label: 'Total saldo $spoken',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSize.chipMaxWidth),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: BrutalChip(
              label: text,
              color: AppColors.yellow,
              size: BrutalChipSize.large,
            ),
          ),
        ),
      ),
    );
  }
}
