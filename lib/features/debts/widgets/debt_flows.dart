import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/database.dart';
import '../../../data/providers.dart';
import '../debts_controller.dart';
import 'debt_form_sheet.dart';
import 'payment_sheet.dart';

// Alur aksi utang yang butuh sheet/konfirmasi. Snackbar ditampilkan lewat
// showBrutalSnack (di atas sheet kalau dipanggil dari dalam sheet).

/// Buka form tambah ([debt] null, arah awal [direction]) / detail utang.
Future<void> openDebtForm(BuildContext context, {DebtView? debt, DebtDirection? direction}) async {
  final message = await showBrutalSheet<String>(
    context,
    (_) => DebtFormSheet(debt: debt, direction: direction ?? DebtDirection.theyOweMe),
  );
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Buka sheet "Catat cicilan".
Future<void> openPaymentSheet(BuildContext context, DebtView debt) async {
  final message = await showBrutalSheet<String>(context, (_) => PaymentSheet(debt: debt));
  if (message != null && context.mounted) showBrutalSnack(context, message);
}

/// Konfirmasi → tandai lunas → snackbar dengan "Urungkan".
Future<void> markDebtPaid(BuildContext context, WidgetRef ref, DebtView v) async {
  final d = v.debt;
  final amount = rupiah(v.remaining);
  final ok = await showBrutalConfirm(
    context,
    title: 'Utang ${d.person} lunas?',
    message: d.direction == DebtDirection.theyOweMe
        ? '${d.person} udah bayar semua sisanya ($amount)?'
        : 'Kamu udah bayar semua sisanya ($amount) ke ${d.person}?',
    confirmLabel: 'Ya, lunas',
  );
  if (!ok || !context.mounted) return;
  // Controller ditangkap dulu: Urungkan tetap jalan walau layar sudah ditutup.
  final controller = ref.read(debtsControllerProvider);
  final paymentId = await controller.markPaid(d.id);
  if (paymentId == null || !context.mounted) return;
  showBrutalSnack(
    context,
    'Utang ${d.person} lunas!',
    actionLabel: 'Urungkan',
    onAction: () => controller.deletePayment(paymentId),
  );
}

/// Buka WhatsApp dengan pesan pengingat; gagal → snackbar.
Future<void> remindDebt(BuildContext context, WidgetRef ref, DebtView v) async {
  final ok = await ref.read(debtsControllerProvider).remind(v);
  if (!ok && context.mounted) showBrutalSnack(context, 'WhatsApp nggak ketemu');
}

/// Hapus satu cicilan (tanpa konfirmasi) + snackbar "Urungkan".
Future<void> deleteDebtPayment(BuildContext context, WidgetRef ref, DebtPayment p) async {
  final controller = ref.read(debtsControllerProvider);
  await controller.deletePayment(p.id);
  if (!context.mounted) return;
  showBrutalSnack(
    context,
    'Cicilan ${rupiah(p.amount)} dihapus.',
    actionLabel: 'Urungkan',
    onAction: () => controller.restorePayment(p),
  );
}
