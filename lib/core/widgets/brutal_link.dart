import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Tautan teks hijau 13/800 (mis. "Lihat semua"). Area sentuh minimal 44 px
/// walau teksnya kecil.
class BrutalLink extends StatelessWidget {
  const BrutalLink({
    super.key,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.style = AppText.link,
  });

  final String label;
  final VoidCallback onTap;

  /// Label pembaca layar kalau teks saja kurang jelas, mis. "Lihat semua transaksi".
  final String? semanticLabel;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppSize.minTouch, minHeight: AppSize.minTouch),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            alignment: Alignment.centerRight,
            child: Text(label, style: style, maxLines: 1),
          ),
        ),
      ),
    );
  }
}
