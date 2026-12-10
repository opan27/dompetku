import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../auto_capture_controller.dart';

/// Status izin "Akses notifikasi" + tombol "Buka pengaturan". Dicek ulang
/// saat app kembali dibuka (layar meng-invalidate [notifPermissionProvider]).
class PermissionCard extends ConsumerWidget {
  const PermissionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final granted = ref.watch(notifPermissionProvider).valueOrNull;
    final ok = granted == true;
    return BrutalBox(
      key: const Key('permission-card'),
      color: ok ? AppColors.mint : AppColors.peach,
      shadow: AppShadow.l,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Akses notifikasi', style: AppText.cardTitle),
              if (granted != null) BrutalChip(label: ok ? 'DIIZINKAN' : 'BELUM DIIZINKAN'),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            ok
                ? 'Dompetku cuma baca notifikasi dari aplikasi yang kamu pilih. Semua diproses di HP, nggak dikirim ke mana-mana.'
                : 'Biar bisa nyatet otomatis, izinkan "Dompetku" di Pengaturan > Akses notifikasi.',
            style: AppText.hint,
          ),
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Buka pengaturan',
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.small,
            onPressed: () => ref.read(autoCaptureControllerProvider).openPermissionSettings(),
          ),
        ],
      ),
    );
  }
}
