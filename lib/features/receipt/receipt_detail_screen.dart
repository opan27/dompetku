import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import 'receipt_detail_controller.dart';
import 'receipt_flow.dart';
import 'receipt_photo_exists.dart';
import 'receipt_review_controller.dart' show ReviewArgs;
import 'widgets/receipt_paper.dart';
import 'widgets/recorded_as.dart';

/// Detail Struk (docs/design/14-detail-struk.html): kertas struk, "Dicatat
/// sebagai", tombol Foto / Ubah / Hapus struk. Dibuka dari Riwayat.
class ReceiptDetailScreen extends ConsumerWidget {
  const ReceiptDetailScreen({super.key, required this.receiptId});

  final int receiptId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(receiptDetailProvider(receiptId));
    final d = async.valueOrNull;
    final photo = d?.receipt.photoPath;
    final hasPhoto = watchReceiptPhotoExists(ref, photo);
    final header = BrutalScreenHeader(
      title: 'Detail struk',
      trailing: hasPhoto ? _PhotoButton(onTap: () => openReceiptPhoto(context, photo!)) : null,
    );
    final children = <Widget>[
      header,
      if (d == null && !async.isLoading)
        Text(
          async.hasError ? 'Waduh, struknya gagal dibuka. Coba lagi ya.' : 'Struknya udah nggak ada, mungkin barusan dihapus.',
          style: AppText.bodyMed,
        ),
      if (d != null) ...[
        ReceiptPaper(detail: d),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, child: const Text('Dicatat sebagai', style: AppText.titleSmall)),
            const SizedBox(height: AppSpace.lg),
            RecordedAsCard(lines: recordedLines(d)),
            const SizedBox(height: AppSpace.lg),
            Text(recordedNote(d), key: const Key('receipt-note'), style: AppText.caption),
            if (outOfSyncNote(d) case final note?) ...[
              const SizedBox(height: AppSpace.lg),
              BrutalNotice(key: const Key('receipt-out-of-sync'), text: note, color: AppColors.peach),
            ],
          ]),
        ),
        Row(children: [
          Expanded(
            child: BrutalButton(
              label: 'Ubah',
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.compact,
              onPressed: () => openReceiptReview(context, ReviewArgs.edit(receiptId)),
            ),
          ),
          const SizedBox(width: AppSpace.lg),
          Expanded(
            child: BrutalButton(
              label: 'Hapus struk',
              variant: BrutalButtonVariant.danger,
              size: BrutalButtonSize.compact,
              singleLine: true,
              onPressed: () => deleteReceiptFlow(context, ref, receiptId),
            ),
          ),
        ]),
      ],
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const Key('receipt-detail-list'),
          padding: AppSpace.screen,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.section),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Tombol "Foto" sky 44 di header.
class _PhotoButton extends StatelessWidget {
  const _PhotoButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BrutalPressable(
        onPressed: onTap,
        semanticLabel: 'Lihat foto struk',
        tooltip: 'Lihat foto struk',
        color: AppColors.sky,
        height: AppSize.iconButton,
        radius: AppRadius.tile,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
        alignment: null,
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          BrutalIcon(BrutalIcons.photo, size: AppSize.receiptPhotoIcon, strokeWidth: AppStroke.iconMedium),
          SizedBox(width: AppSpace.sm),
          Text('Foto', style: AppText.chip),
        ]),
      );
}
