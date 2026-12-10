import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../debts_controller.dart';
import 'debt_avatar.dart';

/// Kartu satu orang (docs/design/11-utang.html): avatar inisial, nama,
/// catatan, sisa + chip jatuh tempo, progress cicilan (kalau sudah dicicil),
/// lalu tombol utama (2fr) + "Lunas" (1fr).
///
/// Piutang → tombol utama "Ingatkan via WA"; Utang → "Catat cicilan"
/// (ngingetin diri sendiri lewat WA nggak masuk akal). Ketuk bagian atas
/// kartu → detail (ubah, riwayat cicilan, hapus).
class DebtCard extends StatelessWidget {
  const DebtCard({
    super.key,
    required this.debt,
    required this.today,
    required this.onDetail,
    required this.onPrimary,
    required this.onPaid,
  });

  final DebtView debt;
  final DateTime today;
  final VoidCallback onDetail;
  final VoidCallback? onPrimary;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context) {
    final d = debt.debt;
    final theyOwe = d.direction == DebtDirection.theyOweMe;
    final chip = debtDueChip(debt, today);
    return BrutalBox(
      radius: AppRadius.cardLarge,
      shadow: AppShadow.lPlus,
      padding: const EdgeInsets.all(AppSpace.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Head(debt: debt, chip: chip, onTap: onDetail),
          if (d.paid > 0) ...[
            const SizedBox(height: AppSpace.xl),
            BrutalProgress(
              value: debt.progress,
              height: AppSize.progressSmall,
              semanticLabel: 'Cicilan ${d.person}',
            ),
            const SizedBox(height: AppSpace.sm),
            Text(debtPaidLine(debt), style: AppText.tileLabel),
          ],
          const SizedBox(height: AppSpace.xl),
          Row(children: [
            Expanded(
              flex: 2,
              child: BrutalButton(
                label: theyOwe ? 'Ingatkan via WA' : 'Catat cicilan',
                semanticLabel: theyOwe ? 'Ingatkan ${d.person} via WA' : 'Catat cicilan ke ${d.person}',
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: onPrimary,
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: BrutalButton(
                label: 'Lunas',
                semanticLabel: 'Tandai utang ${d.person} lunas',
                variant: BrutalButtonVariant.white,
                size: BrutalButtonSize.small,
                singleLine: true,
                onPressed: onPaid,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Baris atas kartu (bisa diketuk → detail).
class _Head extends StatelessWidget {
  const _Head({required this.debt, required this.chip, required this.onTap});

  final DebtView debt;
  final DueChip? chip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = debt.debt;
    final c = chip;
    final note = d.note.trim();
    final spoken = [
      d.person,
      if (note.isNotEmpty) note,
      'sisa ${rupiah(debt.remaining)}',
      if (c != null) c.spoken,
      'ketuk buat detail',
    ].join(', ');
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: Row(children: [
          DebtAvatar(name: d.person),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            flex: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.person, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (note.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(note, style: AppText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ]),
          ),
          const SizedBox(width: AppSpace.md),
          Flexible(
            flex: 2,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(rupiah(debt.remaining), style: AppText.cardTitle, maxLines: 1),
              ),
              if (c != null) ...[
                const SizedBox(height: AppSpace.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: BrutalChip(label: c.label, color: c.color, size: BrutalChipSize.tiny),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
