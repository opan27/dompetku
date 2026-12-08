import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';

/// Kartu nominal putih (bayangan 5,5): label "Nominal" + angka besar
/// (hijau untuk pemasukan) + tombol scan struk sky 52×52.
class AmountCard extends StatelessWidget {
  const AmountCard({super.key, required this.amount, required this.type, required this.onScan});

  final int amount;
  final TxType type;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final color = type == TxType.income ? AppColors.green : AppColors.ink;
    final text = rupiah(amount);
    return BrutalBox(
      radius: AppRadius.card,
      shadow: AppShadow.lPlus,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.big, vertical: AppSpace.card),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Nominal $text',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Nominal', style: AppText.label.copyWith(color: AppColors.muted)),
                  const SizedBox(height: AppSpace.xxs),
                  // 11 digit tetap muat di layar sempit: dikecilkan, bukan dipotong.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(text, key: const Key('add-amount'), style: AppText.amountXL.copyWith(color: color), maxLines: 1),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          BrutalIconButton(
            icon: const BrutalIcon(BrutalIcons.scan, size: AppSize.iconLarge, strokeWidth: AppStroke.iconMedium),
            label: 'Scan struk (segera hadir)',
            color: AppColors.sky,
            size: AppSize.scanButton,
            radius: AppRadius.button,
            onPressed: onScan,
          ),
        ],
      ),
    );
  }
}
