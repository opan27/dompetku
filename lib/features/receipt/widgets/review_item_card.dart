import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show Category;
import '../../../data/providers.dart' show ReceiptItemDraft;
import 'review_item_fields.dart';

/// Kartu satu item di Review Struk: centang, nama & harga bisa diedit
/// langsung, badge CEK + garis bawah oranye untuk item yang ragu, chip
/// kategori (tap = berikutnya, tahan = daftar lengkap) dan chip "untuk …".
class ReviewItemCard extends StatelessWidget {
  const ReviewItemCard({
    super.key,
    required this.item,
    required this.category,
    required this.onToggle,
    required this.onName,
    required this.onAmount,
    required this.onCycleCategory,
    required this.onPickCategory,
    required this.onPickPerson,
  });

  final ReceiptItemDraft item;
  final Category? category;
  final VoidCallback onToggle;
  final ValueChanged<String> onName;
  final ValueChanged<int> onAmount;
  final VoidCallback onCycleCategory;
  final VoidCallback onPickCategory;
  final VoidCallback onPickPerson;

  @override
  Widget build(BuildContext context) {
    final on = item.included;
    final label = item.name.trim().isEmpty ? 'item baru' : item.name.trim();
    return Opacity(
      opacity: on ? 1 : AppMotion.offOpacity,
      child: BrutalBox(
        color: on ? AppColors.surface : AppColors.itemOff,
        radius: AppRadius.button,
        border: AppStroke.medium,
        shadow: AppShadow.m,
        padding: AppSpace.receiptItem,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BrutalPressable(
              onPressed: onToggle,
              selected: on,
              semanticLabel: on ? 'Jangan catat $label' : 'Catat $label',
              width: AppSize.receiptCheck,
              height: AppSize.receiptCheck,
              radius: AppRadius.receiptCheck,
              shadow: AppShadow.none,
              color: on ? AppColors.green : AppColors.surface,
              child: on
                  ? const BrutalIcon(BrutalIcons.check,
                      size: AppSize.receiptCheckIcon, color: AppColors.onGreen, strokeWidth: AppStroke.iconBold)
                  : const SizedBox.shrink(),
            ),
            const SizedBox(width: AppSpace.lg),
            Expanded(child: _body(label)),
          ],
        ),
      ),
    );
  }

  Widget _body(String label) {
    final cat = category;
    final person = item.person;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: ReviewNameField(name: item.name, onChanged: onName)),
              const SizedBox(width: AppSpace.md),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: c.maxWidth * AppSize.receiptAmountMaxFraction),
                child: ReviewAmountField(amount: item.lineTotal, low: item.lowConfidence, label: label, onChanged: onAmount),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Wrap(
          spacing: AppSpace.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('${item.qty} × ${ribuan(item.unitPrice)}', style: AppText.meta),
              if (item.lowConfidence) ...[
                const SizedBox(width: AppSpace.sm),
                Semantics(
                  label: 'perlu dicek',
                  excludeSemantics: true,
                  child: const BrutalBox(
                    color: AppColors.orange,
                    radius: AppRadius.badgeMini,
                    border: AppStroke.hairline,
                    shadow: AppShadow.none,
                    padding: AppSpace.badgeMini,
                    child: Text('CEK', style: AppText.badgeMini),
                  ),
                ),
              ],
            ]),
            _ItemChip(
              label: cat?.name ?? 'Pilih kategori',
              color: cat == null ? AppColors.butter : colorFromHex(cat.color),
              semantic: 'Kategori ${cat?.name ?? 'belum dipilih'}. Ketuk buat ganti, tahan buat pilih dari daftar',
              onTap: onCycleCategory,
              onLongPress: onPickCategory,
            ),
            _ItemChip(
              label: 'untuk ${person ?? 'Saya'}',
              color: person == null ? AppColors.surface : AppColors.ink,
              textColor: person == null ? AppColors.ink : AppColors.yellow,
              semantic: 'Untuk ${person ?? 'Saya'}. Ketuk buat ganti orang',
              onTap: onPickPerson,
            ),
          ],
        ),
      ],
    );
  }
}

/// Chip pill kecil 28 px (area sentuh tetap 44).
class _ItemChip extends StatelessWidget {
  const _ItemChip({
    required this.label,
    required this.color,
    required this.semantic,
    required this.onTap,
    this.textColor = AppColors.ink,
    this.onLongPress,
  });

  final String label;
  final Color color;
  final Color textColor;
  final String semantic;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) => BrutalPressable(
        onPressed: onTap,
        onLongPress: onLongPress,
        semanticLabel: semantic,
        color: color,
        height: AppSize.receiptChip,
        radius: AppRadius.pill,
        border: AppStroke.thin,
        shadow: AppShadow.none,
        padding: AppSpace.receiptChip,
        alignment: null,
        child: Center(
          widthFactor: 1,
          child: Text(label, style: AppText.itemChip.copyWith(color: textColor), maxLines: 1),
        ),
      );
}
