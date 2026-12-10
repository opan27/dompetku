import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_button.dart';
import 'brutal_dialog.dart';
import 'brutal_pressable.dart';

/// Dialog pilih tanggal bulanan 1–[max] (kotak 44, terpilih kuning).
/// Mengembalikan tanggal terpilih atau null kalau batal. Kunci tiap kotak
/// `day-<n>` (untuk test).
Future<int?> showBrutalDayPicker(
  BuildContext context, {
  required int current,
  required String title,
  int max = 31,
  String? hint,
}) =>
    showDialog<int>(
      context: context,
      builder: (context) => BrutalDialog(
        title: title,
        children: [
          if (hint != null) ...[
            Text(hint, style: AppText.hint),
            const SizedBox(height: AppSpace.xl),
          ],
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.md,
            children: [
              for (var d = 1; d <= max; d++)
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
