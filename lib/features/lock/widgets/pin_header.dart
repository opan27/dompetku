import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Baris atas layar PIN (tinggi tetap 44 supaya tata letak tidak lompat):
/// tombol kembali (hanya saat konfirmasi) + badge langkah.
class PinHeader extends StatelessWidget {
  const PinHeader({super.key, this.onBack, this.step});

  /// null = tanpa tombol kembali.
  final VoidCallback? onBack;

  /// Teks badge, mis. "LANGKAH 1/2"; null = tanpa badge.
  final String? step;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSize.iconButton,
      child: Row(
        children: [
          if (onBack != null)
            BrutalIconButton(
              icon: const BrutalIcon(BrutalIcons.back),
              label: 'Ulangi PIN dari awal',
              onPressed: onBack,
            ),
          const Spacer(),
          if (step != null) BrutalChip(label: step!, size: BrutalChipSize.large),
        ],
      ),
    );
  }
}
