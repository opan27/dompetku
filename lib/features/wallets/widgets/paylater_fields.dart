import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/wallet_templates.dart';

/// Template paylater siap pilih (SPayLater, GoPayLater, Kredivo, Akulaku):
/// mengisi nama & warna, nama tetap bisa diubah. Dibungkus [Wrap] (bukan
/// list geser) supaya semua pilihan langsung kelihatan di layar sempit.
class PaylaterTemplatePicker extends StatelessWidget {
  const PaylaterTemplatePicker({super.key, required this.selectedName, required this.onPick});

  /// Nama di kolom nama sekarang; template dengan nama sama tampil terpilih.
  final String selectedName;
  final ValueChanged<WalletTemplate> onPick;

  @override
  Widget build(BuildContext context) {
    final current = selectedName.trim().toLowerCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Pilih cepat', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final t in paylaterTemplates)
            BrutalChip(
              label: t.name,
              color: colorFromHex(t.color),
              selected: t.name.toLowerCase() == current,
              onTap: () => onPick(t),
            ),
        ]),
      ],
    );
  }
}

/// Tombol pilih tanggal jatuh tempo (1–28) — membuka [DueDayPickerSheet].
class DueDayField extends StatelessWidget {
  const DueDayField({super.key, required this.day, required this.onChanged});

  /// null = belum diatur.
  final int? day;
  final ValueChanged<int?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showBrutalSheet<int>(context, (_) => DueDayPickerSheet(selected: day));
    // 0 = "Nggak ada jatuh tempo"; null = batal.
    if (picked != null) onChanged(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final d = day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Tanggal jatuh tempo tagihan', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        BrutalButton(
          key: const Key('due-day-field'),
          label: d == null ? 'Belum diatur' : 'Tiap tgl $d',
          semanticLabel: d == null ? 'Tanggal jatuh tempo, belum diatur' : 'Tanggal jatuh tempo, tiap tanggal $d',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.small,
          onPressed: () => _pick(context),
        ),
        const SizedBox(height: AppSpace.sm),
        const Text('Dompi ingetin H-3 dan hari H selama masih ada utang.', style: AppText.caption),
      ],
    );
  }
}

/// Grid tanggal 1–28 + "Nggak ada jatuh tempo". Pop: tanggal, atau 0 untuk
/// mengosongkan.
class DueDayPickerSheet extends StatelessWidget {
  const DueDayPickerSheet({super.key, this.selected});

  final int? selected;

  @override
  Widget build(BuildContext context) {
    return BrutalSheet(
      title: 'Jatuh tempo tiap tanggal',
      children: [
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (var d = 1; d <= AppSize.dueDayMax; d++)
            BrutalPressable(
              key: ValueKey('due-day-$d'),
              onPressed: () => Navigator.of(context).pop(d),
              width: AppSize.dueDayCell,
              height: AppSize.dueDayCell,
              radius: AppRadius.tile,
              border: AppStroke.medium,
              shadow: d == selected ? AppShadow.m : AppShadow.s,
              selected: d == selected,
              color: d == selected ? AppColors.yellow : AppColors.surface,
              semanticLabel: 'Tanggal $d',
              child: Text('$d', style: AppText.labelHeavy),
            ),
        ]),
        const SizedBox(height: AppSpace.section),
        BrutalButton(
          label: 'Nggak ada jatuh tempo',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.small,
          onPressed: () => Navigator.of(context).pop(0),
        ),
      ],
    );
  }
}
