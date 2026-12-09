import 'dart:math' as math;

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
    final align = alignment;
    final outer = borderRadius ?? BorderRadius.circular(radius);
    final decoration = BoxDecoration(
      color: color,
      borderRadius: outer,
      border: Border.all(color: AppColors.ink, width: border),
      boxShadow: AppShadow.hard(shadow),
    );
    if (!clip) {
      return Container(
        width: width,
        height: height,
        alignment: alignment,
        padding: padding,
        decoration: decoration,
        child: child,
      );
    }
    // Clip di DALAM garis: isi tidak menimpa lengkung garis di sudut.
    final inner =
        Padding(padding: padding, child: align == null ? child : Align(alignment: align, child: child));
    return Container(
      width: width,
      height: height,
      decoration: decoration,
      child: ClipRRect(borderRadius: innerRadius(outer, border), child: inner),
    );
  }
}

/// Radius sisi dalam garis setebal [border] dari kotak ber-radius [outer].
/// Dipakai untuk ClipRRect isi supaya sel/isian tidak keluar dari sudut.
BorderRadius innerRadius(BorderRadius outer, double border) {
  Radius shrink(Radius r) => Radius.elliptical(math.max(0, r.x - border), math.max(0, r.y - border));
  return BorderRadius.only(
    topLeft: shrink(outer.topLeft),
    topRight: shrink(outer.topRight),
    bottomLeft: shrink(outer.bottomLeft),
    bottomRight: shrink(outer.bottomRight),
  );
}
