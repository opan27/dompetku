import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_pressable.dart';

/// Varian warna tombol.
enum BrutalButtonVariant {
  primary(AppColors.green, AppColors.onGreen),
  yellow(AppColors.yellow, AppColors.ink),
  white(AppColors.surface, AppColors.ink),
  mint(AppColors.mint, AppColors.ink),
  sky(AppColors.sky, AppColors.ink),
  peach(AppColors.peach, AppColors.ink), // hapus
  danger(AppColors.surface, AppColors.redText);

  const BrutalButtonVariant(this.background, this.foreground);
  final Color background;
  final Color foreground;
}

/// Ukuran tombol: utama 60, berpasangan 58, sedang 56, sekunder 44.
enum BrutalButtonSize {
  large(AppSize.buttonPrimary, AppStroke.thick, AppShadow.lPlus, AppText.button),

  /// Dua tombol berdampingan (Tersimpan): 58, teks 16/900.
  pair(AppSize.buttonPair, AppStroke.thick, AppShadow.l, AppText.cardTitle),
  medium(AppSize.buttonMedium, AppStroke.thick, AppShadow.l, AppText.button),

  /// Dua tombol aksi berdampingan (Detail struk "Ubah" / "Hapus struk"): 52, teks 15/900.
  compact(AppSize.buttonCompact, AppStroke.thick, AppShadow.l, AppText.titleSmall),
  small(AppSize.buttonSecondary, AppStroke.medium, AppShadow.m, AppText.buttonSmall);

  const BrutalButtonSize(this.height, this.border, this.shadow, this.textStyle);
  final double height;
  final double border;
  final double shadow;
  final TextStyle textStyle;
}

/// Tombol teks bergaya kartun yang "kepencet" saat ditekan.
class BrutalButton extends StatelessWidget {
  const BrutalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BrutalButtonVariant.primary,
    this.size = BrutalButtonSize.large,
    this.icon,
    this.expand = true,
    this.color,
    this.semanticLabel,
    this.singleLine = false,
  });

  final String label;

  /// `null` = tombol nonaktif.
  final VoidCallback? onPressed;
  final BrutalButtonVariant variant;
  final BrutalButtonSize size;

  /// Ikon opsional di kiri label.
  final Widget? icon;

  /// `true` = selebar parent.
  final bool expand;

  /// Menimpa warna latar varian (mis. warna kategori).
  final Color? color;
  final String? semanticLabel;

  /// `true` = label tetap satu baris; kalau tidak muat (tombol sempit, teks
  /// sistem besar) label dikecilkan, bukan turun baris.
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final fg = variant.foreground;
    final style = size.textStyle.copyWith(color: fg);
    final text = singleLine
        ? FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: style, maxLines: 1, softWrap: false))
        : Text(label, style: style, textAlign: TextAlign.center);
    return BrutalPressable(
      onPressed: onPressed,
      color: color ?? variant.background,
      height: size.height,
      width: expand ? double.infinity : null,
      radius: AppRadius.button,
      border: size.border,
      shadow: size.shadow,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
      semanticLabel: semanticLabel ?? label,
      child: IconTheme.merge(
        data: IconThemeData(color: fg, size: AppSize.iconLarge),
        child: icon == null
            ? text
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [icon!, const SizedBox(width: AppSpace.md), Flexible(child: text)],
              ),
      ),
    );
  }
}
