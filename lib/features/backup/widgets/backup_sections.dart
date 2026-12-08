import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../backup_controller.dart';

/// Dompi + balon info backup terakhir.
class BackupIntro extends StatelessWidget {
  const BackupIntro({super.key, required this.lastBackup});

  /// null = belum pernah backup.
  final DateTime? lastBackup;

  @override
  Widget build(BuildContext context) {
    final last = lastBackup;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        DompiMascot(mood: last == null ? DompiMood.wave : DompiMood.happy, size: AppSize.dompiSmall),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: SpeechBubble(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  last == null
                      ? 'Belum pernah backup'
                      : 'Terakhir backup: ${DateFormat('d MMM y, HH.mm', 'id').format(last)}',
                  style: AppText.labelHeavy,
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Datamu cuma ada di HP ini. Backup rutin biar aman kalau HP hilang atau ganti.',
                  style: AppText.meta,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Sakelar "Kunci pakai password" + 2 kolom password.
class BackupPasswordSection extends StatelessWidget {
  const BackupPasswordSection({
    super.key,
    required this.enabled,
    required this.available,
    required this.onToggle,
    required this.password,
    required this.confirm,
    this.errorText,
  });

  final bool enabled;

  /// false = enkripsi belum tersedia di versi ini (sakelar nonaktif).
  final bool available;
  final ValueChanged<bool> onToggle;
  final TextEditingController password;
  final TextEditingController confirm;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalMenuGroup(
          title: 'BUAT BACKUP',
          children: [
            BrutalMenuRow(
              icon: BrutalIcons.lock,
              iconColor: AppColors.lilac,
              label: 'Kunci pakai password',
              sub: available ? 'Opsional, biar file nggak bisa dibuka orang lain' : 'Belum tersedia di versi ini',
              trailing: BrutalToggle(
                value: enabled && available,
                onChanged: available ? onToggle : null,
                semanticLabel: 'Kunci backup pakai password',
              ),
            ),
          ],
        ),
        if (enabled && available) ...[
          const SizedBox(height: AppSpace.section),
          BrutalTextField(
            label: 'Password backup',
            controller: password,
            obscureText: true,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: AppSpace.xl),
          BrutalTextField(
            label: 'Ulangi password',
            controller: confirm,
            obscureText: true,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            errorText ?? 'Catat password-nya. Kalau lupa, backup ini nggak bisa dibuka sama sekali.',
            style: errorText == null ? AppText.caption : AppText.label.copyWith(color: AppColors.redText),
          ),
        ],
      ],
    );
  }
}

/// Kartu hasil terakhir (berhasil / info / gagal), dibacakan pembaca layar.
class BackupStatusCard extends StatelessWidget {
  const BackupStatusCard({super.key, required this.status});

  final BackupStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status.kind) {
      BackupStatusKind.success => AppColors.mint,
      BackupStatusKind.info => AppColors.butter,
      BackupStatusKind.error => AppColors.peach,
    };
    return Semantics(
      liveRegion: true,
      child: BrutalBox(
        color: color,
        shadow: AppShadow.m,
        border: AppStroke.medium,
        radius: AppRadius.button,
        child: Text(status.message, style: AppText.body),
      ),
    );
  }
}
