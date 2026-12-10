import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../saved_controller.dart';

/// Kartu putih ringkasan transaksi: ikon kategori 44 + nama + meta + nominal.
class SavedSummaryCard extends StatelessWidget {
  const SavedSummaryCard({super.key, required this.summary});

  final SavedSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return BrutalBox(
      key: const Key('saved-summary'),
      shadow: AppShadow.lPlus,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.card, vertical: AppSpace.xxl),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            BrutalBox(
              width: AppSize.savedIcon,
              height: AppSize.savedIcon,
              color: s.color,
              radius: AppRadius.txIcon,
              border: AppStroke.medium,
              shadow: AppShadow.none,
              padding: EdgeInsets.zero,
              alignment: Alignment.center,
              child: BrutalIcon(s.icon, size: AppSize.categoryIcon),
            ),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title, style: AppText.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: AppSpace.xxs),
                  Text(s.meta, style: AppText.hint, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.md),
            // Nominal besar dikecilkan supaya nama tetap kebagian tempat.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * AppSize.txAmountMaxFraction),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  s.amountLabel,
                  key: const Key('saved-amount'),
                  maxLines: 1,
                  style: AppText.section.copyWith(color: s.income ? AppColors.green : AppColors.ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
