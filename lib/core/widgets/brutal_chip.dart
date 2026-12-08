import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart';
import 'brutal_pressable.dart';

/// Ukuran chip/badge pill.
enum BrutalChipSize {
  /// Padding 4×10, garis 2, teks 12/900 (status budget, tanggal).
  small(AppSpace.chip, AppStroke.thin, AppText.chip),

  /// Padding 6×12, garis 2.5 (badge "LANGKAH 2/2", "ATUR DUIT TANPA PUSING").
  large(AppSpace.chipLarge, AppStroke.medium, AppText.chip);

  const BrutalChipSize(this.padding, this.border, this.textStyle);
  final EdgeInsets padding;
  final double border;
  final TextStyle textStyle;
}

/// Chip / badge berbentuk pill.
///
/// - Tanpa [onTap]: badge statis (mis. "AMAN", "82% · hati-hati", "JEBOL").
/// - Dengan [onTap]: chip filter yang bisa ditekan (tinggi 36, area sentuh 44);
///   terpilih = latar hitam teks kuning tanpa bayangan, lainnya putih + bayangan S.
class BrutalChip extends StatelessWidget {
  const BrutalChip({
    super.key,
    required this.label,
    this.color = AppColors.surface,
    this.textColor = AppColors.ink,
    this.size = BrutalChipSize.small,
    this.shadow = AppShadow.none,
    this.icon,
    this.onTap,
    this.selected = false,
  });

  final String label;
  final Color color;
  final Color textColor;
  final BrutalChipSize size;
  final double shadow;
  final Widget? icon;
  final VoidCallback? onTap;
  final bool selected;

  static const _filterHeight = 36.0;
  static const _filterPadding = EdgeInsets.symmetric(horizontal: 14);
  static final _filterText = AppText.chip.copyWith(fontSize: 13);

  Widget _content(TextStyle style, Color fg) {
    final text = Text(label, style: style.copyWith(color: fg));
    if (icon == null) return text;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconTheme.merge(data: IconThemeData(color: fg, size: 14), child: icon!),
      const SizedBox(width: AppSpace.xs),
      text,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (onTap != null) {
      final fg = selected ? AppColors.yellow : textColor;
      return BrutalPressable(
        onPressed: onTap,
        selected: selected,
        semanticLabel: label,
        color: selected ? AppColors.ink : color,
        height: _filterHeight,
        radius: AppRadius.pill,
        border: AppStroke.medium,
        shadow: selected ? AppShadow.none : AppShadow.s,
        padding: _filterPadding,
        child: Center(widthFactor: 1, child: _content(_filterText, fg)),
      );
    }
    return BrutalBox(
      color: color,
      radius: AppRadius.pill,
      border: size.border,
      shadow: shadow,
      padding: size.padding,
      child: _content(size.textStyle, textColor),
    );
  }
}
