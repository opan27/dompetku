import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Dialog pilih tanggal jatuh tempo bulanan 1–31. null = batal.
Future<int?> showBillDayPicker(BuildContext context, int current) => showDialog<int>(
      context: context,
      builder: (context) => BrutalDialog(
        title: 'Tanggal jatuh tempo',
        children: [
          const Text('Bulan yang lebih pendek otomatis pakai tanggal terakhirnya.', style: AppText.hint),
          const SizedBox(height: AppSpace.xl),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              for (var d = 1; d <= 31; d++)
                BrutalPressable(
                  key: ValueKey('day-$d'),
                  width: AppSize.minTouch,
                  height: AppSize.minTouch,
                  radius: AppRadius.tile,
                  color: d == current ? AppColors.yellow : AppColors.surface,
                  shadow: d == current ? AppShadow.none : AppShadow.s,
                  selected: d == current,
                  semanticLabel: 'Tanggal $d',
                  onPressed: () => Navigator.of(context).pop(d),
                  child: Text('$d', style: AppText.labelHeavy),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.big),
          BrutalButton(
            label: 'Batal',
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.medium,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
