import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'brutal_pressable.dart';

/// Nama warna palet untuk pembaca layar.
String paletteColorName(Color c) {
  if (c == AppColors.mint) return 'Hijau mint';
  if (c == AppColors.sky) return 'Biru langit';
  if (c == AppColors.lilac) return 'Ungu lilac';
  if (c == AppColors.peach) return 'Peach';
  if (c == AppColors.pink) return 'Pink';
  if (c == AppColors.butter) return 'Kuning butter';
  if (c == AppColors.yellow) return 'Kuning';
  return 'Warna lain';
}

/// Deret bulatan warna 44 px (garis 2.5). Terpilih: naik (−2,−2), bayangan M,
/// titik hitam di tengah. Bawaan: [AppPalette.pastel].
class BrutalColorPicker extends StatelessWidget {
  const BrutalColorPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.colors = AppPalette.pastel,
  });

  final Color? selected;
  final ValueChanged<Color> onChanged;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.lg,
      runSpacing: AppSpace.lg,
      children: [
        for (final c in colors)
          BrutalPressable(
            onPressed: () => onChanged(c),
            color: c,
            width: AppSize.colorSwatch,
            height: AppSize.colorSwatch,
            radius: AppRadius.pill,
            border: AppStroke.medium,
            shadow: c == selected ? AppShadow.m : AppShadow.s,
            offset: c == selected ? AppShadow.liftOffset : Offset.zero,
            selected: c == selected,
            semanticLabel: 'Warna ${paletteColorName(c)}',
            child: c == selected
                ? Container(
                    width: AppSize.swatchMark,
                    height: AppSize.swatchMark,
                    decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}
