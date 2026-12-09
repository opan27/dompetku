import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Header Catat versi layar pendek: tombol kembali + tab tipe (+ tombol hapus
/// saat edit) dalam satu baris. Judul tidak tampil, tetap dibacakan pembaca layar.
class AddCompactHeader extends StatelessWidget {
  const AddCompactHeader({
    super.key,
    required this.title,
    required this.onBack,
    required this.tabs,
    this.trailing,
  });

  final String title;
  final VoidCallback onBack;
  final Widget tabs;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BrutalIconButton(icon: const BrutalIcon(BrutalIcons.back), label: 'Kembali', onPressed: onBack),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Semantics(header: true, label: title, child: tabs),
        ),
        if (trailing != null) ...[const SizedBox(width: AppSpace.md), trailing!],
      ],
    );
  }
}
