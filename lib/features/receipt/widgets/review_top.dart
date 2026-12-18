import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date.dart';
import '../../../core/widgets/widgets.dart';
import '../receipt_review_controller.dart';

/// "14.02" dari [d].
String jamTitik(DateTime d) {
  final l = d.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}.${l.minute.toString().padLeft(2, '0')}';
}

/// Meta struk: "18 Des 2026 · 14.02 · BCA" (jam/metode hanya kalau ada).
String receiptMeta(DateTime at, {required bool hasTime, String? method, String methodPrefix = ''}) => [
      tanggalSingkat(at, withYear: true),
      if (hasTime) jamTitik(at),
      if (method != null && method.trim().isNotEmpty) '$methodPrefix${method.trim()}',
    ].join(' · ');

/// Kartu kuning: gambar mini struk (tap = lihat penuh), toko, tanggal · jam ·
/// metode bayar, dan tombol pensil untuk mengubah semuanya.
class ReviewHeaderCard extends StatelessWidget {
  const ReviewHeaderCard({super.key, required this.state, required this.onEdit, required this.onPhoto});

  final ReviewState state;
  final VoidCallback onEdit;

  /// null = tidak ada foto.
  final VoidCallback? onPhoto;

  @override
  Widget build(BuildContext context) {
    final d = state.draft;
    final merchant = d.merchant.trim();
    return BrutalBox(
      color: AppColors.yellow,
      radius: AppRadius.card,
      border: AppStroke.thick,
      shadow: AppShadow.l,
      padding: AppSpace.receiptCard,
      child: Row(children: [
        ReceiptThumb(path: onPhoto == null ? null : d.photoPath, onTap: onPhoto),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(merchant.isEmpty ? 'Toko belum kebaca' : merchant,
                style: AppText.cardTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: AppSpace.xxs),
            Text(receiptMeta(d.purchasedAt, hasTime: state.hasTime, method: d.paymentMethod),
                style: AppText.tileLabel, maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: AppSpace.md),
        BrutalIconButton(
          icon: const BrutalIcon(BrutalIcons.edit, size: AppSize.receiptBannerIcon),
          label: 'Ubah toko dan tanggal',
          size: AppSize.receiptEditButton,
          radius: AppRadius.pinBox,
          shadow: AppShadow.none,
          onPressed: onEdit,
        ),
      ]),
    );
  }
}

/// Gambar mini struk 52×64: foto asli kalau ada, selain itu garis-garis ala struk.
class ReceiptThumb extends StatelessWidget {
  const ReceiptThumb({super.key, required this.path, required this.onTap});

  final String? path;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = path;
    return BrutalPressable(
      onPressed: onTap,
      semanticLabel: onTap == null ? 'Foto struk nggak ada' : 'Lihat foto struk',
      tooltip: onTap == null ? null : 'Lihat foto struk',
      width: AppSize.receiptThumbWidth,
      height: AppSize.receiptThumbHeight,
      radius: AppRadius.receiptThumb,
      shadow: AppShadow.s,
      padding: p == null ? AppSpace.receiptThumb : EdgeInsets.zero,
      child: p == null
          ? const _ThumbLines()
          : ClipRRect(
              borderRadius: innerRadius(BorderRadius.circular(AppRadius.receiptThumb), AppStroke.medium),
              child: SizedBox.expand(
                child: Image.file(File(p), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const _ThumbLines()),
              ),
            ),
    );
  }
}

class _ThumbLines extends StatelessWidget {
  const _ThumbLines();

  static Widget _line(double widthFactor, double h, Color color) => FractionallySizedBox(
        widthFactor: widthFactor,
        alignment: Alignment.centerLeft,
        child: Container(
          height: h,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.badgeMini)),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _line(0.7, AppSize.receiptThumbHead, AppColors.ink),
          const SizedBox(height: AppSpace.xs),
          _line(1, AppSize.receiptThumbLine, AppColors.thumbLine),
          const SizedBox(height: AppSpace.xs),
          _line(0.85, AppSize.receiptThumbLine, AppColors.thumbLine),
          const SizedBox(height: AppSpace.xs),
          _line(1, AppSize.receiptThumbLine, AppColors.thumbLine),
          const SizedBox(height: AppSpace.xs),
          _line(0.6, AppSize.receiptThumbLine, AppColors.thumbLine),
          const Spacer(),
          _line(0.8, AppSize.receiptThumbHead, AppColors.ink),
        ],
      );
}

/// Banner selisih: peach + 2 pilihan selama belum dipilih, mint setelah
/// dipilih / kalau cocok. Kosong kalau TOTAL struk tidak terbaca.
class DiffBanner extends StatelessWidget {
  const DiffBanner({super.key, required this.state, required this.onChoose});

  final ReviewState state;
  final ValueChanged<DiffChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final total = state.draft.receiptTotal;
    if (total == null) return const SizedBox.shrink();
    if (state.needsChoice) {
      return BrutalBox(
        key: const Key('diff-banner-peach'),
        color: AppColors.peach,
        radius: AppRadius.button,
        border: AppStroke.medium,
        shadow: AppShadow.none,
        padding: AppSpace.receiptItem,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            liveRegion: true,
            child: _IconText(BrutalIcons.warning, 'Selisih ${rupiah(state.difference.abs())} dengan total struk'),
          ),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            Expanded(child: _BannerButton('Pakai total struk', () => onChoose(DiffChoice.receipt))),
            const SizedBox(width: AppSpace.md),
            Expanded(child: _BannerButton('Pakai jumlah item', () => onChoose(DiffChoice.items))),
          ]),
        ]),
      );
    }
    final text = switch (state.choice) {
      _ when !state.hasDifference => 'Cocok dengan total struk',
      DiffChoice.receipt => 'Pakai total struk ${rupiah(total)}',
      _ => 'Pakai jumlah item ${rupiah(state.totals.computed)}',
    };
    return BrutalBox(
      key: const Key('diff-banner-mint'),
      color: AppColors.mint,
      radius: AppRadius.button,
      border: AppStroke.medium,
      shadow: AppShadow.none,
      padding: AppSpace.receiptItem,
      child: _IconText(BrutalIcons.check, text),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText(this.icon, this.text);

  final BrutalIcons icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        BrutalIcon(icon, size: AppSize.receiptBannerIcon, strokeWidth: AppStroke.iconMedium),
        const SizedBox(width: AppSpace.md),
        Expanded(child: Text(text, style: AppText.label)),
      ]);
}

class _BannerButton extends StatelessWidget {
  const _BannerButton(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => BrutalPressable(
        onPressed: onTap,
        semanticLabel: label,
        height: AppSize.receiptBannerButton,
        width: double.infinity,
        radius: AppRadius.receiptBannerButton,
        border: AppStroke.thin,
        shadow: AppShadow.s,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: AppText.chip, maxLines: 1),
        ),
      );
}
