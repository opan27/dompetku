import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../../../services/backup_gateways.dart';
import '../auto_capture_controller.dart';

/// Baris sakelar utama "Catat otomatis".
class AutoCaptureToggleRow extends ConsumerWidget {
  const AutoCaptureToggleRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(autoCaptureOnProvider);
    Future<void> change(bool v) async {
      final message = await ref.read(autoCaptureControllerProvider).setAutoCapture(v);
      if (context.mounted) showBrutalSnack(context, message);
    }

    return BrutalMenuRow(
      icon: BrutalIcons.bell,
      iconColor: AppColors.mint,
      label: 'Catat otomatis',
      sub: 'Notifikasi transaksi jadi draft di Beranda',
      trailing: BrutalToggle(value: on, semanticLabel: 'Catat otomatis', onChanged: change),
    );
  }
}

/// Grup "REKAM NOTIFIKASI": sakelar rekam, jumlah rekaman, Export .txt,
/// Hapus rekaman (dengan konfirmasi).
class RecordSection extends ConsumerWidget {
  const RecordSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(notifRecordOnProvider);
    final count = ref.watch(notifRecordCountProvider).valueOrNull ?? 0;
    final canShare = ref.watch(shareGatewayProvider).isAvailable;
    final controller = ref.read(autoCaptureControllerProvider);

    Future<void> export() async {
      final message = await controller.exportRecords();
      if (message != null && context.mounted) showBrutalSnack(context, message);
    }

    Future<void> clear() async {
      final ok = await showBrutalConfirm(
        context,
        title: 'Hapus semua rekaman?',
        message: '$count rekaman notifikasi bakal dihapus dari HP ini dan nggak bisa dibalikin.',
        confirmLabel: 'Ya, hapus',
        danger: true,
      );
      if (!ok) return;
      await controller.clearRecords();
      if (context.mounted) showBrutalSnack(context, 'Rekaman notifikasi dihapus.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        BrutalMenuGroup(
          title: 'REKAM NOTIFIKASI',
          children: [
            BrutalMenuRow(
              icon: BrutalIcons.book,
              iconColor: AppColors.lilac,
              label: 'Rekam notifikasi',
              sub: 'Simpan teks mentah di HP buat bikin pembaca khusus',
              trailing: BrutalToggle(value: on, semanticLabel: 'Rekam notifikasi', onChanged: controller.setRecord),
            ),
            BrutalMenuRow(
              icon: BrutalIcons.history,
              iconColor: AppColors.butter,
              label: count == 0 ? 'Belum ada rekaman' : '$count rekaman',
              sub: 'Cuma tersimpan di HP ini',
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xxl),
        BrutalButton(
          label: 'Export .txt',
          variant: BrutalButtonVariant.yellow,
          size: BrutalButtonSize.medium,
          onPressed: count == 0 || !canShare ? null : export,
        ),
        const SizedBox(height: AppSpace.xl),
        BrutalButton(
          label: 'Hapus rekaman',
          variant: BrutalButtonVariant.danger,
          size: BrutalButtonSize.medium,
          onPressed: count == 0 ? null : clear,
        ),
      ],
    );
  }
}
