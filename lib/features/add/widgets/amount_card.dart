import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';

/// Kartu nominal putih ringkas (tinggi 72, bayangan 5,5): label "Nominal" + angka 34
/// (hijau untuk pemasukan) + tombol "Tempel dari notifikasi" butter dan scan
/// struk sky 52×52 (masing-masing disembunyikan kalau callback-nya null, mis.
/// scanner tidak didukung / mode edit).
class AmountCard extends StatelessWidget {
  const AmountCard({super.key, required this.amount, required this.type, this.onScan, this.onPaste});

  final int amount;
  final TxType type;
  final VoidCallback? onScan;
  final VoidCallback? onPaste;

  static const pasteLabel = 'Tempel dari notifikasi';

  @override
  Widget build(BuildContext context) {
    final color = type == TxType.income ? AppColors.green : AppColors.ink;
    final text = rupiah(amount);
    return BrutalBox(
      radius: AppRadius.card,
      shadow: AppShadow.lPlus,
      height: AppSize.amountCard,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.big),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Nominal $text',
              excludeSemantics: true,
              // 11 digit / teks sistem besar tetap muat di kartu ringkas:
              // dikecilkan, bukan dipotong.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Nominal', style: AppText.label.copyWith(color: AppColors.muted)),
                    Text(text,
                        key: const Key('add-amount'), style: AppText.amountL.copyWith(color: color), maxLines: 1),
                  ],
                ),
              ),
            ),
          ),
          if (onPaste != null) ...[
            const SizedBox(width: AppSpace.lg),
            BrutalIconButton(
              key: const Key('add-paste'),
              icon: const BrutalIcon(BrutalIcons.paste, size: AppSize.iconLarge, strokeWidth: AppStroke.iconMedium),
              label: pasteLabel,
              color: AppColors.butter,
              size: AppSize.scanButton,
              radius: AppRadius.button,
              onPressed: onPaste,
            ),
          ],
          if (onScan != null) ...[
            SizedBox(width: onPaste != null ? AppSpace.md : AppSpace.xl),
            BrutalIconButton(
              icon: const BrutalIcon(BrutalIcons.scan, size: AppSize.iconLarge, strokeWidth: AppStroke.iconMedium),
              label: 'Scan struk',
              color: AppColors.sky,
              size: AppSize.scanButton,
              radius: AppRadius.button,
              onPressed: onScan,
            ),
          ],
        ],
      ),
    );
  }
}
