import 'package:flutter/material.dart';

import '../tokens.dart';
import 'brutal_box.dart';
import 'brutal_button.dart';

/// Dialog bergaya kartun: kartu putih bergaris tebal + bayangan XL.
class BrutalDialog extends StatelessWidget {
  const BrutalDialog({super.key, required this.title, required this.children});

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

/// Dialog konfirmasi ya/batal. `true` hanya jika user menekan [confirmLabel].
/// [danger] = tombol konfirmasi bergaya bahaya (teks merah), mis. hapus.
Future<bool> showBrutalConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => BrutalDialog(
      title: title,
      children: [
        Text(message, style: AppText.bodyMed),
        const SizedBox(height: AppSpace.big),
        BrutalButton(
          label: confirmLabel,
          variant: danger ? BrutalButtonVariant.danger : BrutalButtonVariant.primary,
          size: BrutalButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpace.xl),
        BrutalButton(
          label: cancelLabel,
          variant: BrutalButtonVariant.white,
          size: BrutalButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    ),
  );
  return ok ?? false;
}
