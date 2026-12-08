import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';

/// Baris pill dompet yang bisa digeser (terpilih: hitam, teks kuning).
/// [label] opsional di depan, mis. "Dari"/"Ke" untuk transfer.
class WalletPillRow extends StatelessWidget {
  const WalletPillRow({
    super.key,
    required this.wallets,
    required this.selectedId,
    required this.onPick,
    this.label,
    this.emptyText = 'Belum ada dompet. Bikin dulu di menu Dompet ya.',
  });

  final List<WalletWithBalance> wallets;
  final int? selectedId;
  final ValueChanged<int> onPick;
  final String? label;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      if (label != null)
        SizedBox(
          width: AppSize.pillRowLabel,
          child: Align(alignment: Alignment.centerLeft, child: Text(label!, style: AppText.labelHeavy)),
        ),
      if (wallets.isEmpty)
        Align(alignment: Alignment.centerLeft, child: Text(emptyText, style: AppText.caption)),
      for (final w in wallets)
        Padding(
          padding: const EdgeInsets.only(right: AppSpace.md),
          child: BrutalChip(label: w.name, selected: w.id == selectedId, onTap: () => onPick(w.id)),
        ),
    ];
    return SizedBox(
      height: AppSize.walletPillRow,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenH),
        children: children,
      ),
    );
  }
}
