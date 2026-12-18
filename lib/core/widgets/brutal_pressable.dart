import 'package:flutter/material.dart';

import '../tokens.dart';

/// Dasar semua elemen yang bisa "kepencet": saat ditekan elemen bergeser
/// sebesar offset bayangan dan bayangannya hilang (80 ms), lalu balik.
class BrutalPressable extends StatefulWidget {
  const BrutalPressable({
    super.key,
    required this.child,
    required this.onPressed,
    this.onLongPress,
    this.color = AppColors.surface,
    this.radius = AppRadius.button,
    this.border = AppStroke.medium,
    this.shadow = AppShadow.m,
    this.width,
    this.height,
    this.padding = EdgeInsets.zero,
    this.semanticLabel,
    this.tooltip,
    this.selected,
    this.alignment = Alignment.center,
    this.offset = Offset.zero,
  });

  final Widget child;

  /// `null` = nonaktif (tidak bisa ditekan, tampil pudar).
  final VoidCallback? onPressed;

  /// Aksi tahan lama (mis. chip kategori: tahan = daftar lengkap).
  final VoidCallback? onLongPress;
  final Color color;
  final double radius;
  final double border;
  final double shadow;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;
  final String? tooltip;
  final bool? selected;

  /// Posisi isi. `null` = ukuran mengikuti isi (untuk chip/pill).
  final AlignmentGeometry? alignment;

  /// Geser visual saat diam, mis. [AppShadow.liftOffset] untuk item terpilih.
  final Offset offset;

  @override
  State<BrutalPressable> createState() => _BrutalPressableState();
}

class _BrutalPressableState extends State<BrutalPressable> {
  bool _down = false;

  bool get _enabled => widget.onPressed != null;

  void _set(bool v) {
    if (_enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final shadow = _down ? 0.0 : widget.shadow;
    final shift = widget.shadow - shadow;
    final dx = _down ? shift : widget.offset.dx;
    final dy = _down ? shift : widget.offset.dy;
    Widget box = AnimatedContainer(
      duration: AppDuration.press,
      curve: Curves.easeOut,
      width: widget.width,
      height: widget.height,
      padding: widget.padding,
      alignment: widget.alignment,
      transform: Matrix4.translationValues(dx, dy, 0),
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(color: AppColors.ink, width: widget.border),
        boxShadow: AppShadow.hard(shadow),
      ),
      child: widget.child,
    );

    // Aksi tap dipasang langsung di Semantics: GestureDetector di bawahnya
    // tidak ikut ke pohon semantik (bisa terbuang oleh excludeSemantics).
    box = Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onPressed,
      onLongPress: _enabled ? widget.onLongPress : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _set(true),
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: widget.onPressed,
        onLongPress: _enabled ? widget.onLongPress : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppSize.minTouch, minHeight: AppSize.minTouch),
          // Align menjaga ukuran visual tetap, area sentuh minimal 44 px.
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Opacity(opacity: _enabled ? 1 : AppMotion.disabledOpacity, child: box),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      box = Tooltip(message: widget.tooltip!, excludeFromSemantics: true, child: box);
    }
    return box;
  }
}
