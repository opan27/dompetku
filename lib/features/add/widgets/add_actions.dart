import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_router.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart' show Transaction;
import '../../../data/providers.dart';
import '../../receipt/receipt_flow.dart' show showReceiptLinkedSnack;
import '../../saved/saved_controller.dart';
import '../add_controller.dart';
import 'note_sheet.dart';

/// Snackbar singkat bergaya app (mengganti snackbar sebelumnya).
void showAddSnack(ScaffoldMessengerState messenger, String text,
    {Duration duration = AppDuration.snack, SnackBarAction? action}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: AppText.labelHeavy.copyWith(color: AppColors.surface)),
      duration: duration,
      action: action,
      behavior: SnackBarBehavior.floating,
    ));
}

/// Tutup layar Catat: pop kalau bisa; kalau dibuka langsung (tanpa riwayat
/// navigasi) dan ada router, pindah ke Beranda.
void closeAddScreen(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null && !router.canPop()) {
    router.go(AppRoutes.home);
    return;
  }
  Navigator.of(context).maybePop();
}

/// Date picker bahasa Indonesia; hasilnya ke controller.
Future<void> pickAddDate(BuildContext context, WidgetRef ref, AddArgs args, DateTime current) async {
  final today = ref.read(todayProvider);
  final last = current.isAfter(today) ? current : today;
  final picked = await showDatePicker(
    context: context,
    locale: const Locale('id'),
    initialDate: current,
    firstDate: DateTime(2000),
    lastDate: last,
    helpText: 'Pilih tanggal',
    cancelText: 'Batal',
    confirmText: 'Pilih',
  );
  if (picked != null) ref.read(addControllerProvider(args).notifier).setDate(picked);
}

/// Time picker 24 jam berteks Indonesia; hasilnya ke controller.
Future<void> pickAddTime(BuildContext context, WidgetRef ref, AddArgs args, DateTime current) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(current),
    helpText: 'Pilih jam',
    cancelText: 'Batal',
    confirmText: 'Pilih',
    hourLabelText: 'Jam',
    minuteLabelText: 'Menit',
    errorInvalidText: 'Jamnya nggak valid',
    builder: (context, child) => Localizations.override(
      context: context,
      locale: const Locale('id'),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    ),
  );
  if (picked != null) ref.read(addControllerProvider(args).notifier).setTime(picked.hour, picked.minute);
}

/// Buka bottom sheet catatan; hasilnya ke controller (batal = tidak berubah).
Future<void> editAddNote(BuildContext context, WidgetRef ref, AddArgs args, String current) async {
  final note = await showNoteSheet(context, current);
  if (note != null) ref.read(addControllerProvider(args).notifier).setNote(note);
}

/// Simpan transaksi baru → layar Tersimpan (menggantikan Catat); edit →
/// kembali + snackbar singkat; gagal → tampilkan pesan repository.
Future<void> saveAdd(BuildContext context, WidgetRef ref, AddArgs args) async {
  if (_blockedByReceipt(context, ref, args)) return;
  final messenger = ScaffoldMessenger.of(context);
  final (:id, :error) = await ref.read(addControllerProvider(args).notifier).save();
  if (error != null) {
    showAddSnack(messenger, error);
    return;
  }
  if (id == null || !context.mounted) return;
  if (args.txId == null) {
    openSavedScreen(context, id);
    return;
  }
  showAddSnack(messenger, 'Perubahan tersimpan!');
  closeAddScreen(context);
}

/// Konfirmasi → hapus → kembali + snackbar "Urungkan" 5 detik.
Future<void> deleteAdd(BuildContext context, WidgetRef ref, AddArgs args) async {
  if (_blockedByReceipt(context, ref, args)) return;
  final ok = await showBrutalConfirm(
    context,
    title: 'Hapus transaksi ini?',
    message: 'Transaksinya bakal dihapus dan saldo dompet ikut balik. Masih bisa diurungkan sebentar kok.',
    confirmLabel: 'Ya, hapus',
    danger: true,
  );
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  // Repository ditangkap dulu: tombol Urungkan jalan setelah layar ditutup.
  final repo = ref.read(transactionRepositoryProvider);
  final Transaction? deleted;
  try {
    deleted = await ref.read(addControllerProvider(args).notifier).delete();
  } on ReceiptLinkedException catch (e) {
    if (context.mounted) showReceiptLinkedSnack(context, e.receiptId, message: e.message);
    return;
  } on DataException catch (e) {
    showAddSnack(messenger, e.message);
    return;
  }
  if (deleted case final tx?) {
    showAddSnack(
      messenger,
      'Transaksi dihapus.',
      duration: AppDuration.undo,
      action: SnackBarAction(
        label: 'Urungkan',
        textColor: AppColors.yellow,
        onPressed: () async {
          if (!await undoDelete(repo, tx)) showAddSnack(messenger, undoFailedMessage);
        },
      ),
    );
  }
  if (context.mounted) closeAddScreen(context);
}

/// Transaksi yang diedit bagian dari struk → jangan ubah/hapus dari sini;
/// tampilkan snackbar "Buka struk". true = aksi diblokir.
bool _blockedByReceipt(BuildContext context, WidgetRef ref, AddArgs args) {
  final receiptId = ref.read(addControllerProvider(args)).valueOrNull?.original?.receiptId;
  if (receiptId == null) return false;
  showReceiptLinkedSnack(context, receiptId);
  return true;
}
