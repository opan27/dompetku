import 'package:flutter/widgets.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Kotak-kotak ikon 44 px ([categoryIconChoices]). Terpilih: berwarna
/// [color], naik (−2,−2), bayangan M; lainnya putih bayangan S.
class CategoryIconPicker extends StatelessWidget {
  const CategoryIconPicker({super.key, required this.selected, required this.color, required this.onChanged});

  /// Nama ikon terpilih, mis. 'food'.
  final String selected;

  /// Warna kategori (latar ikon terpilih).
  final Color color;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.lg,
      runSpacing: AppSpace.lg,
      children: [
        for (final (name, label) in categoryIconChoices)
          BrutalPressable(
            key: ValueKey('icon-$name'),
            onPressed: () => onChanged(name),
            color: name == selected ? color : AppColors.surface,
            width: AppSize.colorSwatch,
            height: AppSize.colorSwatch,
            radius: AppRadius.txIcon,
            border: AppStroke.medium,
            shadow: name == selected ? AppShadow.m : AppShadow.s,
            offset: name == selected ? AppShadow.liftOffset : Offset.zero,
            selected: name == selected,
            semanticLabel: 'Ikon $label',
            child: BrutalIcon(categoryIconOf(name)),
          ),
      ],
    );
  }
}
