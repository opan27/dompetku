import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'brutal_pressable.dart';

/// Ubin kategori di Catat: 76×72, radius 18, garis 2.5, ikon 22 + label 12/800.
///
/// Terpilih: latar kuning, bayangan (5,5), naik (−2,−2). Lainnya: warna
/// kategori, bayangan (2,2). Presentasional — data kategori dipetakan di layar.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.selected = false,
    this.semanticLabel,
    this.width = AppSize.categoryTileWidth,
    this.height = AppSize.categoryTileHeight,
  });

  /// Nama kategori, mis. "Makan".
  final String label;

  /// Ikon garis, mis. `BrutalIcon(BrutalIcons.food, size: AppSize.categoryIcon)`.
  final Widget icon;

  /// Warna kategori (dipakai saat tidak terpilih).
  final Color color;

  /// `null` = nonaktif.
  final VoidCallback? onTap;
  final bool selected;

  /// Default: "Kategori [label]".
  final String? semanticLabel;

  /// Ukuran tile; default 76×72. Catat memakai tile ringkas yang lebarnya
  /// dihitung dari lebar layar.
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return BrutalPressable(
      onPressed: onTap,
      selected: selected,
      semanticLabel: semanticLabel ?? 'Kategori $label',
      color: selected ? AppColors.yellow : color,
      width: width,
      height: height,
      radius: AppRadius.categoryTile,
      border: AppStroke.medium,
      shadow: selected ? AppShadow.lPlus : AppShadow.s,
      offset: selected ? AppShadow.liftOffset : Offset.zero,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTheme.merge(
            data: const IconThemeData(color: AppColors.ink, size: AppSize.categoryIcon),
            child: icon,
          ),
          const SizedBox(height: AppSpace.xs),
          // Label panjang (mis. "Nongkrong") dikecilkan, bukan dipotong.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: AppText.tileLabel, maxLines: 1),
          ),
        ],
      ),
    );
  }
}
