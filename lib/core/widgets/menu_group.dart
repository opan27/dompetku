import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart';
import 'brutal_icon.dart';
import 'dashed_divider.dart';

/// Grup menu ala layar Akun: judul badge 13/900 (mis. "DATA") di atas kartu
/// putih (radius 20, garis 3, bayangan L) berisi [BrutalMenuRow] yang dipisah
/// garis putus-putus.
class BrutalMenuGroup extends StatelessWidget {
  const BrutalMenuGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null) ...[
          Semantics(header: true, child: Text(title!, style: AppText.groupTitle)),
          const SizedBox(height: AppSpace.md),
        ],
        BrutalBox(
          radius: AppRadius.card,
          shadow: AppShadow.l,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const DashedDivider(),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Satu baris menu: kotak ikon 38 berwarna, label 15/800 + sub 12/600,
/// kanan [trailing] (default chevron kalau bisa di-tap). Tinggi minimum 56.
class BrutalMenuRow extends StatelessWidget {
  const BrutalMenuRow({
    super.key,
    required this.icon,
    required this.label,
    this.sub,
    this.iconColor = AppColors.mint,
    this.onTap,
    this.trailing,
  });

  final BrutalIcons icon;
  final String label;
  final String? sub;
  final Color iconColor;

  /// `null` = baris statis (mis. kanan berisi sakelar sendiri).
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.menuRow),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Row(
          children: [
            BrutalBox(
              width: AppSize.menuIcon,
              height: AppSize.menuIcon,
              color: iconColor,
              radius: AppRadius.txIcon,
              border: AppStroke.thin,
              shadow: AppShadow.none,
              padding: EdgeInsets.zero,
              alignment: Alignment.center,
              child: BrutalIcon(icon, size: AppSize.menuGlyph),
            ),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppText.body),
                  if (sub != null) ...[
                    const SizedBox(height: AppSpace.xxs),
                    Text(sub!, style: AppText.meta),
                  ],
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              const BrutalIcon(BrutalIcons.chevronRight, size: AppSize.menuGlyph, strokeWidth: AppStroke.iconBold),
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      label: sub == null ? label : '$label, $sub',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: row,
      ),
    );
  }
}
