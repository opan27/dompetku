import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../debts_controller.dart';
import 'debt_flows.dart';

/// Bagian "Sudah lunas (n)" yang bisa dibuka-tutup. Tidak tampil kalau
/// kosong. Ketuk baris → detail (mis. hapus cicilan kalau salah lunas).
class PaidSection extends ConsumerWidget {
  const PaidSection({super.key, required this.debts});

  final List<DebtView> debts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (debts.isEmpty) return const SizedBox.shrink();
    final open = ref.watch(debtsPaidOpenProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.huge),
        BrutalPressable(
          onPressed: () => ref.read(debtsPaidOpenProvider.notifier).state = !open,
          height: AppSize.buttonSecondary,
          radius: AppRadius.tile,
          shadow: AppShadow.s,
          padding: AppSpace.field,
          semanticLabel: 'Sudah lunas, ${debts.length} catatan, ${open ? 'tutup' : 'buka'}',
          child: Row(children: [
            Expanded(child: Text('Sudah lunas (${debts.length})', style: AppText.titleSmall)),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: AppDuration.select,
              child: const BrutalIcon(BrutalIcons.chevronDown),
            ),
          ]),
        ),
        if (open)
          for (final v in debts) ...[
            const SizedBox(height: AppSpace.xl),
            _PaidTile(key: ValueKey('paid-${v.debt.id}'), debt: v),
          ],
      ],
    );
  }
}

class _PaidTile extends StatelessWidget {
  const _PaidTile({super.key, required this.debt});

  final DebtView debt;

  @override
  Widget build(BuildContext context) {
    final d = debt.debt;
    final amount = rupiah(d.amount);
    return BrutalPressable(
      onPressed: () => openDebtForm(context, debt: debt),
      color: AppColors.mint,
      height: AppSize.menuRow,
      radius: AppRadius.tile,
      shadow: AppShadow.s,
      padding: AppSpace.field,
      semanticLabel: '${d.person}, $amount, lunas, ketuk buat detail',
      child: Row(children: [
        Expanded(child: Text(d.person, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: AppSpace.md),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(amount, style: AppText.amountRow, maxLines: 1),
          ),
        ),
        const SizedBox(width: AppSpace.md),
        const BrutalChip(label: 'LUNAS', size: BrutalChipSize.tiny),
      ]),
    );
  }
}
