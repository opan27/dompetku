// Navigasi alur scan struk pintar: buka Review Struk & penampil foto.
// Pakai Navigator (bukan go_router) supaya hasil Review bisa dikembalikan
// ke pemanggil (layar Catat) dan jalan juga di test tanpa router.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app_router.dart';
import '../../core/widgets/widgets.dart';
import '../../data/providers.dart' show ReceiptLinkedException;
import '../../services/ocr/receipt_scanner.dart' show ReceiptScanResult;
import 'receipt_detail_screen.dart';
import 'receipt_review_controller.dart';
import 'receipt_review_screen.dart';
import 'widgets/receipt_photo_viewer.dart';

/// Hasil layar Review Struk.
sealed class ReviewResult {
  const ReviewResult();
}

/// Struk tersimpan dengan id [receiptId] (snackbar sudah ditampilkan Review).
class ReviewSaved extends ReviewResult {
  const ReviewSaved(this.receiptId);
  final int receiptId;
}

/// "Cuma catat total aja": isi form Catat dengan [scan].
class ReviewQuick extends ReviewResult {
  const ReviewQuick(this.scan);
  final ReceiptScanResult scan;
}

/// Buka Review Struk. null = keluar tanpa simpan.
Future<ReviewResult?> openReceiptReview(BuildContext context, ReviewArgs args) =>
    Navigator.of(context).push<ReviewResult>(
      MaterialPageRoute(builder: (_) => ReceiptReviewScreen(args: args)),
    );

/// Lihat foto struk layar penuh (cubit untuk zoom).
Future<void> openReceiptPhoto(BuildContext context, String path) => Navigator.of(context).push<void>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => ReceiptPhotoViewer(path: path)),
    );

/// Buka Detail Struk [receiptId]: lewat go_router kalau ada (rute
/// `/receipt`), selain itu Navigator biasa (test tanpa router).
Future<void> openReceiptDetail(BuildContext context, int receiptId) => receiptOpener(context)(receiptId);

/// Pembuka Detail Struk yang router/Navigator-nya ditangkap sekarang, jadi
/// tetap jalan walau [context] sudah tidak terpasang (mis. aksi snackbar).
Future<void> Function(int receiptId) receiptOpener(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  final nav = Navigator.of(context);
  return (id) => router != null
      ? router.push<void>(AppRoutes.receipt(id))
      : nav.push<void>(MaterialPageRoute(builder: (_) => ReceiptDetailScreen(receiptId: id)));
}

/// Label aksi untuk membuka struk asal transaksi/piutang.
const openReceiptLabel = 'Buka struk';

/// Snackbar "Transaksi ini bagian dari struk…" + aksi "Buka struk".
void showReceiptLinkedSnack(BuildContext context, int receiptId, {String? message}) {
  final open = receiptOpener(context);
  showBrutalSnack(
    context,
    message ?? ReceiptLinkedException.transaction(receiptId).message,
    actionLabel: openReceiptLabel,
    onAction: () => open(receiptId),
  );
}
