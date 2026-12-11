import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';

/// Kolom isian bergaris: tinggi 56, radius 16, garis 2.5, bayangan M,
/// label opsional di atas (13/800).
class BrutalTextField extends StatelessWidget {
  const BrutalTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.obscureText = false,
    this.maxLength,
    this.prefix,
    this.suffix,
    this.height = AppSize.field,
    this.autofocus = false,
    this.enabled = true,
    this.textCapitalization = TextCapitalization.none,
    this.autocorrect = true,
  });

  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final int? maxLength;

  /// Ikon di kiri (mis. kaca pembesar di kolom cari).
  final Widget? prefix;

  /// Widget di kanan (mis. tombol lihat sandi — beri tooltip).
  final Widget? suffix;

  /// 56 default; kolom cari Riwayat pakai 50.
  final double height;
  final bool autofocus;
  final bool enabled;

  /// Mis. [TextCapitalization.characters] untuk kata konfirmasi "HAPUS".
  final TextCapitalization textCapitalization;
  final bool autocorrect;

  @override
  Widget build(BuildContext context) {
    final field = Container(
      height: height,
      padding: AppSpace.field,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(color: AppColors.ink, width: AppStroke.medium),
        boxShadow: AppShadow.hard(AppShadow.m),
      ),
      child: Row(
        children: [
          if (prefix != null) ...[
            IconTheme.merge(data: const IconThemeData(color: AppColors.ink, size: AppSize.icon), child: prefix!),
            const SizedBox(width: AppSpace.lg),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              inputFormatters: inputFormatters,
              obscureText: obscureText,
              maxLength: maxLength,
              autofocus: autofocus,
              enabled: enabled,
              textCapitalization: textCapitalization,
              autocorrect: autocorrect,
              cursorColor: AppColors.ink,
              style: AppText.input,
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: AppText.input.copyWith(color: AppColors.muted),
              ).copyWith(counterText: ''),
            ),
          ),
          if (suffix != null) suffix!,
        ],
      ),
    );
    if (label == null) return field;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Text(label!, style: AppText.label)),
          const SizedBox(height: AppSpace.sm),
          field,
        ],
      ),
    );
  }
}
