import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../services/backup_gateways.dart';
import '../../services/backup_service.dart';
import 'backup_controller.dart';
import 'widgets/backup_dialogs.dart';
import 'widgets/backup_sections.dart';

/// Backup & pulihkan (PRD §6.11, §7): file `.dompetku` lewat share sheet,
/// pulihkan dari file pilihan user. Semua di HP, tanpa internet.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _usePassword = false;
  String? _passwordError;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  BackupController get _controller => ref.read(backupControllerProvider.notifier);

  Future<void> _create() async {
    String? password;
    if (_usePassword) {
      final error = validateBackupPassword(_password.text, _confirm.text);
      setState(() => _passwordError = error);
      if (error != null) return;
      password = _password.text;
    }
    await _controller.createAndShare(password: password);
  }

  Future<void> _restore() async {
    final picked = await _controller.pickBackup();
    if (picked == null || !mounted) return;
    if (!await confirmRestore(context, picked.info) || !mounted) return;
    String? errorText;
    while (true) {
      String? password;
      if (picked.info.encrypted) {
        if (!mounted) return;
        password = await askBackupPassword(context, errorText: errorText);
        if (password == null) return;
      }
      final error = await _controller.restore(picked, password: password);
      if (error != BackupError.wrongPassword || !picked.info.encrypted) return;
      errorText = 'Password salah. Coba lagi ya.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(backupControllerProvider);
    final lastBackup = ref.watch(lastBackupProvider).valueOrNull;
    final canEncrypt = ref.watch(backupServiceProvider).canEncrypt;
    final canShare = ref.watch(shareGatewayProvider).isAvailable;
    final canPick = ref.watch(filePickerGatewayProvider).isAvailable;
    final busy = state.busy;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: AppSpace.screen,
          children: [
            const BrutalScreenHeader(title: 'Backup & pulihkan'),
            const SizedBox(height: AppSpace.section),
            BackupIntro(lastBackup: lastBackup),
            const SizedBox(height: AppSpace.huge),
            BackupPasswordSection(
              enabled: _usePassword,
              available: canEncrypt,
              onToggle: (v) => setState(() {
                _usePassword = v;
                _passwordError = null;
              }),
              password: _password,
              confirm: _confirm,
              errorText: _passwordError,
            ),
            const SizedBox(height: AppSpace.section),
            BrutalButton(
              label: busy == BackupBusy.creating ? 'Lagi bikin backup…' : 'Buat backup',
              icon: const BrutalIcon(BrutalIcons.backup, color: AppColors.onGreen),
              onPressed: busy == null && canShare ? _create : null,
            ),
            if (!canShare) ...[
              const SizedBox(height: AppSpace.md),
              const Text('Bagikan file backup belum aktif di versi ini.', style: AppText.caption),
            ],
            const SizedBox(height: AppSpace.huge),
            Semantics(header: true, child: const Text('PULIHKAN', style: AppText.groupTitle)),
            const SizedBox(height: AppSpace.md),
            const Text(
              'Pilih file backup Dompetku (.dompetku). Data di HP ini bakal diganti isi backup.',
              style: AppText.bodyMed,
            ),
            const SizedBox(height: AppSpace.xl),
            BrutalButton(
              label: switch (busy) {
                BackupBusy.checking => 'Lagi ngecek file…',
                BackupBusy.restoring => 'Lagi memulihkan…',
                _ => 'Pulihkan dari file',
              },
              variant: BrutalButtonVariant.white,
              size: BrutalButtonSize.medium,
              onPressed: busy == null && canPick ? _restore : null,
            ),
            if (!canPick) ...[
              const SizedBox(height: AppSpace.md),
              const Text('Pilih file belum aktif di versi ini.', style: AppText.caption),
            ],
            if (state.status != null) ...[
              const SizedBox(height: AppSpace.huge),
              BackupStatusCard(status: state.status!),
            ],
          ],
        ),
      ),
    );
  }
}
