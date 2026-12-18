import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart';
import 'brutal_button.dart';
import 'brutal_icon.dart';

/// Catatan kecil bergaris (tanpa bayangan): ikon + teks, opsional satu tombol
/// aksi di bawahnya. Dipakai untuk peringatan ringan, mis. "Struk ini sudah
/// tidak sinkron" atau "Piutang ini dari struk".
class BrutalNotice extends StatelessWidget {
  const BrutalNotice({
    super.key,
    required this.text,
    this.icon = BrutalIcons.warning,
    this.color = AppColors.butter,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final BrutalIcons icon;
  final Color color;

  /// Tombol aksi (tampil kalau [actionLabel] & [onAction] diisi).
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null && onAction != null;
    return BrutalBox(
      color: color,
      radius: AppRadius.button,
      border: AppStroke.medium,
      shadow: AppShadow.none,
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          BrutalIcon(icon, size: AppSize.icon, strokeWidth: AppStroke.iconMedium),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(text, style: AppText.label)),
        ]),
        if (hasAction) ...[
          const SizedBox(height: AppSpace.lg),
          BrutalButton(
            label: actionLabel!,
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.small,
            singleLine: true,
            onPressed: onAction,
          ),
        ],
      ]),
    );
  }
}
