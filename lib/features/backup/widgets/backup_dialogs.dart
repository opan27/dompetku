import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/backup_service.dart';

/// Kerangka dialog bergaya kartun: kartu putih bergaris tebal.
class BrutalDialogFrame extends StatelessWidget {
  const BrutalDialogFrame({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(AppSpace.huge),
        child: BrutalBox(
          shadow: AppShadow.xl,
          padding: const EdgeInsets.all(AppSpace.big),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text(title, style: AppText.section)),
                const SizedBox(height: AppSpace.xl),
                ...children,
              ],
            ),
          ),
        ),
      );
}

/// "Data sekarang akan diganti…" — true jika user setuju menimpa.
Future<bool> confirmRestore(BuildContext context, BackupInspection info) async {
  final created = info.createdAt;
  final from = created == null
      ? 'file ini'
      : 'backup tanggal ${DateFormat('d MMM y, HH.mm', 'id').format(created)}';
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => BrutalDialogFrame(
      title: 'Ganti data sekarang?',
      children: [
        Text(
          'Data sekarang akan diganti isi $from. Transaksi yang belum di-backup bakal hilang.',
          style: AppText.bodyMed,
        ),
        const SizedBox(height: AppSpace.big),
        BrutalButton(
          label: 'Ya, ganti data',
          variant: BrutalButtonVariant.danger,
          size: BrutalButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpace.xl),
        BrutalButton(
          label: 'Batal',
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Minta password backup terenkripsi; null = batal.
Future<String?> askBackupPassword(BuildContext context, {String? errorText}) =>
    showDialog<String>(context: context, builder: (_) => _PasswordDialog(errorText: errorText));

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({this.errorText});
  final String? errorText;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.isEmpty) return;
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) => BrutalDialogFrame(
        title: 'Backup ini dikunci',
        children: [
          const Text('Masukin password yang kamu pakai waktu bikin backup.', style: AppText.bodyMed),
          const SizedBox(height: AppSpace.xl),
          BrutalTextField(
            label: 'Password backup',
            controller: _controller,
            obscureText: true,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          if (widget.errorText != null) ...[
            const SizedBox(height: AppSpace.md),
            Text(widget.errorText!, style: AppText.label.copyWith(color: AppColors.redText)),
          ],
          const SizedBox(height: AppSpace.big),
          BrutalButton(label: 'Buka backup', size: BrutalButtonSize.medium, onPressed: _submit),
          const SizedBox(height: AppSpace.xl),
          BrutalButton(
            label: 'Batal',
            variant: BrutalButtonVariant.white,
            size: BrutalButtonSize.medium,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
}
