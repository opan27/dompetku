import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Kotak bergaris hitam tebal + bayangan keras tanpa blur.
class BrutalBox extends StatelessWidget {
  const BrutalBox({
    super.key,
    required this.child,
    this.color = AppColors.surface,
    this.radius = AppRadius.card,
    this.borderRadius,
    this.border = AppStroke.thick,
    this.shadow = AppShadow.lPlus,
    this.padding = const EdgeInsets.all(AppSpace.card),
    this.width,
    this.height,
    this.alignment,
    this.clip = false,
  });

  final Widget child;
  final Color color;
  final double radius;

  /// Kalau diisi, menimpa [radius] (mis. balon chat dengan sudut berbeda).
  final BorderRadius? borderRadius;
  final double border;

  /// Offset bayangan (pakai [AppShadow]); 0 = tanpa bayangan.
  final double shadow;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  /// Potong isi sesuai sudut (mis. tab/progress).
  final bool clip;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: alignment,
      padding: padding,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius ?? BorderRadius.circular(radius),
        border: Border.all(color: AppColors.ink, width: border),
        boxShadow: AppShadow.hard(shadow),
      ),
      child: child,
    );
  }
}
