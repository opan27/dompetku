import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../pin_controller.dart';

/// Bagian bawah setelah PIN tersimpan: tanya sidik jari (kalau perangkat
/// mendukung — TIDAK pernah aktif otomatis) lalu tombol "Masuk ke dompetku".
class PinDonePanel extends StatelessWidget {
  const PinDonePanel({
    super.key,
    required this.offer,
    required this.onAnswer,
    required this.onEnter,
  });

  final BioOffer offer;
  final ValueChanged<bool> onAnswer;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final asking = offer == BioOffer.asking || offer == BioOffer.enabling;
    if (!asking) {
      return BrutalButton(label: 'Masuk ke dompetku', onPressed: onEnter);
    }
    final busy = offer == BioOffer.enabling;
    return BrutalBox(
      border: AppStroke.thick,
      shadow: AppShadow.l,
      radius: AppRadius.button,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.fingerprint, color: AppColors.ink, size: AppSize.iconLarge),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Semantics(
                  header: true,
                  child: const Text('Mau buka pakai sidik jari?', style: AppText.cardTitle),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          const Text('Lebih cepat. PIN tetap bisa dipakai kapan aja.', style: AppText.meta),
          const SizedBox(height: AppSpace.xl),
          Row(
            children: [
              Expanded(
                child: BrutalButton(
                  label: 'Nanti saja',
                  variant: BrutalButtonVariant.white,
                  size: BrutalButtonSize.small,
                  onPressed: busy ? null : () => onAnswer(false),
                ),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: BrutalButton(
                  label: busy ? 'Tempel jari…' : 'Ya, aktifkan',
                  variant: BrutalButtonVariant.yellow,
                  size: BrutalButtonSize.small,
                  onPressed: busy ? null : () => onAnswer(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
