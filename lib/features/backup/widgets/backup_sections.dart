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

/// Pilihan "Buat backup": sakelar "Sertakan foto struk" + sakelar "Kunci
/// pakai password" & 2 kolom password (password hanya tampil kalau enkripsi
/// tersedia).
class BackupOptionsSection extends StatelessWidget {
  const BackupOptionsSection({
    super.key,
    required this.includePhotos,
    required this.onPhotosToggle,
    required this.showPassword,
    required this.passwordEnabled,
    required this.onPasswordToggle,
    required this.password,
    required this.confirm,
    this.errorText,
  });

  static const photosLabel = 'Sertakan foto struk di backup';
  static const passwordLabel = 'Kunci backup pakai password';

  final bool includePhotos;
  final ValueChanged<bool> onPhotosToggle;
  final bool showPassword;
  final bool passwordEnabled;
  final ValueChanged<bool> onPasswordToggle;
  final TextEditingController password;
  final TextEditingController confirm;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final enabled = showPassword && passwordEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BrutalMenuGroup(
          title: 'BUAT BACKUP',
          children: [
            BrutalMenuRow(
              icon: BrutalIcons.image,
              iconColor: AppColors.butter,
              label: 'Sertakan foto struk',
              sub: 'File backup jadi lebih gede, tapi fotonya ikut aman',
              trailing: BrutalToggle(
                value: includePhotos,
                onChanged: onPhotosToggle,
                semanticLabel: photosLabel,
              ),
            ),
            if (showPassword)
              BrutalMenuRow(
                icon: BrutalIcons.lock,
                iconColor: AppColors.lilac,
                label: 'Kunci pakai password',
                sub: 'Opsional, biar file nggak bisa dibuka orang lain',
                trailing: BrutalToggle(
                  value: passwordEnabled,
                  onChanged: onPasswordToggle,
                  semanticLabel: passwordLabel,
                ),
              ),
          ],
        ),
        if (enabled) ...[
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
