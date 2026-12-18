import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../receipt_review_controller.dart';

/// Kartu ringkasan: subtotal item, diskon, pajak, penyesuaian, total dicatat.
class ReviewSummaryCard extends StatelessWidget {
  const ReviewSummaryCard({super.key, required this.state});

  final ReviewState state;

  @override
  Widget build(BuildContext context) {
    final t = state.totals;
    final d = state.draft;
    return BrutalBox(
      key: const Key('review-summary'),
      radius: AppRadius.button,
      border: AppStroke.medium,
      shadow: AppShadow.none,
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _row('Subtotal item', rupiah(t.itemsTotal)),
        if (d.discount > 0) _row('Diskon', rupiah(-d.discount)),
        if (d.taxIncluded)
          _row('PPN (sudah termasuk)', rupiah(0))
        else if (d.tax > 0)
          _row('Pajak & service', rupiah(d.tax)),
        if (t.adjustment != 0) _row('Penyesuaian', rupiah(t.adjustment, sign: true)),
        const SizedBox(height: AppSpace.sm),
        const DashedDivider(),
        const SizedBox(height: AppSpace.sm),
        _row('Total dicatat', rupiah(t.totalRecorded), style: AppText.titleSmall, key: const Key('review-total')),
      ]),
    );
  }

  Widget _row(String label, String value, {TextStyle style = AppText.label, Key? key}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.line),
        child: Row(key: key, children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: AppSpace.md),
          Text(value, style: style),
        ]),
      );
}

/// Bar bawah putih bergaris atas: kalimat ringkasan + tombol Simpan.
class ReviewBottomBar extends StatelessWidget {
  const ReviewBottomBar({super.key, required this.state, required this.onSave});

  final ReviewState state;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final summary = state.needsChoice
        ? 'Pilih dulu: pakai total struk atau jumlah item.'
        : reviewSummary(state);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.ink, width: AppStroke.thick)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: AppSpace.receiptBottom,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              liveRegion: true,
              child: Text(summary,
                  key: const Key('review-sentence'),
                  style: AppText.tileLabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: AppSpace.sm),
            BrutalButton(
              label: state.saving ? 'Menyimpan…' : 'Simpan',
              size: BrutalButtonSize.medium,
              onPressed: state.canSave ? onSave : null,
            ),
          ]),
        ),
      ),
    );
  }
}
