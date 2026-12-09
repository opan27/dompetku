import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../wallets_controller.dart';
import 'wallet_form_sheet.dart';

// Alur aksi dompet yang butuh konfirmasi. Tiap fungsi mengembalikan pesan
// snackbar (atau null kalau batal); yang menampilkan snackbar si pemanggil.

/// Buka form tambah ([wallet] null) / ubah dompet, lalu tampilkan hasilnya.
Future<void> openWalletForm(BuildContext context, {WalletWithBalance? wallet}) async {
  final message = await showBrutalSheet<String>(context, (_) => WalletFormSheet(wallet: wallet));
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Arsipkan / keluarkan dari arsip.
Future<String> setWalletArchived(WidgetRef ref, Wallet wallet, bool archived) async {
  await ref.read(walletsControllerProvider).setArchived(wallet.id, archived);
  return archived ? 'Dompet ${wallet.name} diarsipkan.' : 'Dompet ${wallet.name} aktif lagi.';
}

/// Hapus dompet. Dompet yang punya transaksi tidak bisa dihapus (PRD §5):
/// kalau masih aktif, tawarkan arsip.
Future<String?> deleteWalletFlow(BuildContext context, WidgetRef ref, Wallet wallet) async {
  final controller = ref.read(walletsControllerProvider);
  if (await controller.isInUse(wallet.id)) {
    if (!context.mounted) return null;
    return _offerArchive(context, ref, wallet);
  }
  if (!context.mounted) return null;
  final ok = await showBrutalConfirm(
    context,
    title: 'Hapus ${wallet.name}?',
    message: 'Dompet ini belum punya transaksi, jadi aman dihapus. Tapi nggak bisa dibalikin lho.',
    confirmLabel: 'Ya, hapus',
    danger: true,
  );
  if (!ok) return null;
  final result = await controller.delete(wallet.id);
  if (result == WalletDeleteResult.deleted) return 'Dompet ${wallet.name} dihapus.';
  if (!context.mounted) return null;
  return _offerArchive(context, ref, wallet);
}

Future<String?> _offerArchive(BuildContext context, WidgetRef ref, Wallet wallet) async {
  const reason = WalletInUseException();
  if (wallet.archived) {
    return 'Dompet ${wallet.name} masih punya transaksi, jadi tetap disimpan di arsip.';
  }
  final archive = await showBrutalConfirm(
    context,
    title: 'Belum bisa dihapus',
    message: reason.message,
    confirmLabel: 'Arsipkan aja',
  );
  if (!archive) return null;
  return setWalletArchived(ref, wallet, true);
}
