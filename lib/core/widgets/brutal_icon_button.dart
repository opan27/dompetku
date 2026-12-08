import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_pressable.dart';

/// Tombol ikon kotak 44×44 (mis. kembali, lonceng). Label wajib untuk aksesibilitas.
class BrutalIconButton extends StatelessWidget {
  const BrutalIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.surface,
    this.size = AppSize.iconButton,
    this.radius = AppRadius.tile,
    this.border = AppStroke.medium,
    this.shadow = AppShadow.m,
    this.badge,
  });

  final Widget icon;

  /// Dipakai sebagai label Semantics dan tooltip, mis. "Kembali".
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final double size;
  final double radius;
  final double border;
  final double shadow;

  /// Widget kecil di pojok kanan atas (mis. badge jumlah notifikasi).
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final button = BrutalPressable(
      onPressed: onPressed,
      color: color,
      width: size,
      height: size,
      radius: radius,
      border: border,
      shadow: shadow,
      semanticLabel: label,
      tooltip: label,
      child: IconTheme.merge(data: const IconThemeData(color: AppColors.ink, size: AppSize.icon), child: icon),
    );
    if (badge == null) return button;
    return Stack(
      clipBehavior: Clip.none,
      children: [button, Positioned(top: AppSize.badgeOffset, right: AppSize.badgeOffset, child: ExcludeSemantics(child: badge!))],
    );
  }
}
