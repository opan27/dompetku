// Logika layar Detail Struk (spec scan struk §7): baris "Dicatat sebagai",
// catatan pembagian, dan hapus + Urungkan 5 detik.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart';
import '../../services/ocr/receipt_scanner.dart' show receiptPhotoStoreProvider;

/// Satu baris "Dicatat sebagai": transaksi per kategori atau piutang orang.
@immutable
class RecordedLine {
  const RecordedLine({
    required this.title,
    required this.sub,
    required this.amount,
    required this.color,
    required this.isDebt,
  });

  final String title;
  final String sub;
  final int amount;
  final Color color;
  final bool isDebt;

  String get initials => TxRow.initialsOf(isDebt ? title.replaceFirst('Piutang ', '') : title);
}

/// Baris "Dicatat sebagai" dari [d]: transaksi (urut nominal) lalu piutang.
List<RecordedLine> recordedLines(ReceiptDetail d) => [
      for (final t in d.transactions)
        RecordedLine(
          title: t.category?.name ?? 'Tanpa kategori',
          sub: t.tx.note,
          amount: t.tx.amount,
          color: t.category == null ? AppColors.sky : colorFromHex(t.category!.color),
          isDebt: false,
        ),
      for (final v in d.debts)
        RecordedLine(
          title: 'Piutang ${v.debt.person}',
          sub: [
            for (final i in d.includedItems)
              if (i.personName?.trim().toLowerCase() == v.debt.person.trim().toLowerCase())
                i.qty > 1 ? '${i.name} ${i.qty}×' : i.name,
          ].join(', '),
          amount: v.debt.amount,
          color: AppColors.lilac,
          isDebt: true,
        ),
    ];

/// "Diskon Rp 2.000 dibagi proporsional ke tiap bagian. Total keluar dari BCA: Rp 75.800."
/// Total = uang yang benar-benar keluar dari dompet struk
/// ([ReceiptDetail.walletOutflow]): transaksi + piutang ber-dompet.
String recordedNote(ReceiptDetail d) {
  final r = d.receipt;
  final parts = [
    if (r.discount > 0) 'diskon ${rupiah(r.discount)}',
    if (r.tax > 0 && !r.taxIncluded) 'pajak ${rupiah(r.tax)}',
    if (r.adjustment != 0) 'penyesuaian ${rupiah(r.adjustment, sign: true)}',
  ];
  final joined = parts.join(' dan ');
  final share = joined.isEmpty
      ? ''
      : '${joined[0].toUpperCase()}${joined.substring(1)} dibagi proporsional ke tiap bagian. ';
  final wallet = d.wallet?.name ?? 'dompet';
  return '${share}Total keluar dari $wallet: ${rupiah(d.walletOutflow)}.';
}

/// Catatan kalau isi struk sudah tidak cocok dengan transaksi & piutangnya
/// (data lama yang sempat diubah di luar struk); null kalau masih sinkron.
String? outOfSyncNote(ReceiptDetail d) => d.outOfSync
    ? 'Hmm, transaksi & piutang struk ini sekarang totalnya ${rupiah(d.actualTotal)}, '
        'beda sama struknya ${rupiah(d.totalRecorded)}. Ketuk Ubah lalu Simpan biar rapi lagi ya.'
    : null;

/// Pesan kalau "Urungkan" gagal memulihkan struk.
const receiptUndoFailed = 'Gagal mengurungkan. Struknya udah nggak bisa dibalikin.';

/// Konfirmasi → hapus struk (+ transaksi & piutangnya) → tutup layar →
/// snackbar "Urungkan" 5 detik. Foto struk baru dihapus setelah jendela
/// urungkan lewat tanpa diurungkan.
Future<void> deleteReceiptFlow(BuildContext context, WidgetRef ref, int id) async {
  final ok = await showBrutalConfirm(
    context,
    title: 'Hapus struk ini?',
    message: 'Semua transaksi & piutang dari struk ini ikut kehapus, saldo dompet balik. '
        'Masih bisa diurungkan sebentar kok.',
    confirmLabel: 'Ya, hapus',
    danger: true,
  );
  if (!ok || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  // Ditangkap dulu: Urungkan tetap jalan setelah layar ditutup.
  final repo = ref.read(receiptRepositoryProvider);
  final photos = ref.read(receiptPhotoStoreProvider);
  final ReceiptSnapshot? snap;
  try {
    snap = await repo.deleteReceipt(id);
  } catch (_) {
    _snack(messenger, 'Waduh, struknya gagal dihapus. Coba lagi ya.');
    return;
  }
  if (snap == null) return;
  if (context.mounted) Navigator.of(context).maybePop();
  var undone = false;
  final bar = _snack(
    messenger,
    'Struk dihapus.',
    duration: AppDuration.undo,
    action: SnackBarAction(
      label: 'Urungkan',
      textColor: AppColors.yellow,
      onPressed: () async {
        undone = true;
        try {
          await repo.restoreReceipt(snap!);
        } catch (_) {
          _snack(messenger, receiptUndoFailed);
        }
      },
    ),
  );
  bar.closed.then((_) {
    if (!undone) photos.delete(snap!.photoPath);
  });
}

ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _snack(
  ScaffoldMessengerState messenger,
  String text, {
  Duration duration = AppDuration.snack,
  SnackBarAction? action,
}) {
  messenger.hideCurrentSnackBar();
  return messenger.showSnackBar(SnackBar(
    content: Text(text, style: AppText.labelHeavy.copyWith(color: AppColors.surface)),
    duration: duration,
    behavior: SnackBarBehavior.floating,
    action: action,
  ));
}
