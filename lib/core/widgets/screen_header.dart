import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_icon.dart';
import 'brutal_icon_button.dart';

/// Header layar: tombol kembali 44 (otomatis kalau bisa kembali) + judul 22/900
/// + [trailing] opsional (chip / tombol) di kanan.
class BrutalScreenHeader extends StatelessWidget {
  const BrutalScreenHeader({
    super.key,
    required this.title,
    this.trailing,
    this.showBack,
    this.onBack,
  });

  final String title;
  final Widget? trailing;

  /// `null` = tampil kalau navigator bisa pop.
  final bool? showBack;

  /// Default: `Navigator.maybePop`.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final back = showBack ?? Navigator.of(context).canPop();
    return Row(
      children: [
        if (back) ...[
          BrutalIconButton(
            icon: const BrutalIcon(BrutalIcons.back),
            label: 'Kembali',
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: AppSpace.xl),
        ],
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.md), trailing!],
      ],
    );
  }
}
