import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../auto_capture_controller.dart';

/// Hasil sheet sumber: pilih dompet (`walletId` null = belum dipilih) atau
/// hapus aplikasi dari daftar.
typedef SourceChoice = ({int? walletId, bool remove});

/// Sheet atur satu aplikasi: "Masuk ke dompet mana?" (chip dompet aktif +
/// "Belum dipilih") dan "Hapus dari daftar".
class SourceSheet extends ConsumerWidget {
  const SourceSheet({super.key, required this.source});

  final NotifSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(walletsProvider).valueOrNull ?? const <WalletWithBalance>[];
    void done(SourceChoice c) => Navigator.of(context).pop<SourceChoice>(c);
    return BrutalSheet(
      title: source.appLabel,
      children: [
        const Text('Masuk ke dompet mana?', style: AppText.label),
        const SizedBox(height: AppSpace.sm),
        Text('Transaksi dari notifikasi ${source.appLabel} bakal dicatat ke dompet ini.', style: AppText.hint),
        const SizedBox(height: AppSpace.xl),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.md, children: [
          for (final w in wallets)
            BrutalChip(
              label: w.name,
              selected: source.walletId == w.id,
              onTap: () => done((walletId: w.id, remove: false)),
            ),
          BrutalChip(
            label: 'Belum dipilih',
            selected: source.walletId == null,
            onTap: () => done((walletId: null, remove: false)),
          ),
        ]),
        const SizedBox(height: AppSpace.huge),
        BrutalButton(
          label: 'Hapus dari daftar',
          variant: BrutalButtonVariant.danger,
          size: BrutalButtonSize.medium,
          onPressed: () => done((walletId: source.walletId, remove: true)),
        ),
      ],
    );
  }
}

/// Buka [SourceSheet] lalu simpan pilihan dompet / hapus (+ Urungkan).
Future<void> openSourceSheet(BuildContext context, WidgetRef ref, NotifSource source) async {
  final controller = ref.read(autoCaptureControllerProvider);
  final choice = await showBrutalSheet<SourceChoice>(context, (_) => SourceSheet(source: source));
  if (choice == null || !context.mounted) return;
  if (choice.remove) {
    await controller.removeSource(source.packageName);
    if (!context.mounted) return;
    showBrutalSnack(context, '${source.appLabel} dihapus dari daftar.',
        actionLabel: 'Urungkan', onAction: () => controller.restoreSource(source));
    return;
  }
  if (choice.walletId == source.walletId) return;
  final error = await controller.setWallet(source.packageName, choice.walletId);
  if (error != null && context.mounted) showBrutalSnack(context, error);
}
