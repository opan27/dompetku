import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../export_controller.dart';

/// Kartu ringkasan rentang: tanggal + jumlah transaksi (kosong → teks santai).
class ExportSummary extends StatelessWidget {
  const ExportSummary({super.key, required this.selection, required this.count});

  final ExportSelection selection;

  /// null = masih dihitung.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final n = count;
    final empty = n == 0;
    return BrutalBox(
      key: const Key('export-summary'),
      color: empty ? AppColors.peach : AppColors.mint,
      shadow: AppShadow.l,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(exportRangeLabel(selection.from, selection.to), style: AppText.cardTitle),
            const SizedBox(height: AppSpace.sm),
            Text(
              switch (n) {
                null => 'Lagi ngitung transaksi…',
                0 => 'Belum ada transaksi di rentang ini. Coba pilih tanggal lain ya.',
                _ => '$n transaksi siap di-export',
              },
              style: empty ? AppText.hint : AppText.body,
            ),
          ],
        ),
      ),
    );
  }
}
