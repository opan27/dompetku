// Logika layar Tersimpan (PRD §6.5): ringkasan transaksi, status budget
// kategorinya, dan navigasi keluar. Hanya turunan provider data-layer,
// tanpa query sendiri.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app_router.dart';
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../add/add_screen.dart';
import 'saved_screen.dart';

// ─── Ringkasan transaksi ─────────────────────────────────────────────────

/// Isi kartu ringkasan (siap tampil).
@immutable
class SavedSummary {
  const SavedSummary({
    required this.title,
    required this.meta,
    required this.amountLabel,
    required this.income,
    required this.icon,
    required this.color,
  });

  final String title;

  /// "Makan · GoPay · hari ini 12.10".
  final String meta;

  /// Nominal berformat [rupiah] + tanda (keluar −, masuk +, transfer tanpa tanda).
  final String amountLabel;
  final bool income;
  final BrutalIcons icon;
  final Color color;
}

/// Waktu di meta: "hari ini 12.10", "kemarin 12.10", "5 Des 12.10", "5 Des 2025 12.10".
String savedWhen(DateTime date, DateTime today) {
  final d = date.toLocal();
  final day = DateTime(d.year, d.month, d.day);
  final time = DateFormat('HH.mm', 'id').format(d);
  if (day == today) return 'hari ini $time';
  if (day == DateTime(today.year, today.month, today.day - 1)) return 'kemarin $time';
  return '${DateFormat(d.year == today.year ? 'd MMM' : 'd MMM y', 'id').format(d)} $time';
}

SavedSummary savedSummaryOf(TxView v, DateTime today) {
  final t = v.tx;
  final transfer = t.type == TxType.transfer;
  final category = v.category;
  final name = transfer ? 'Transfer' : (category?.name ?? 'Tanpa kategori');
  final note = t.note.trim();
  final wallet = v.toWallet == null ? v.wallet.name : '${v.wallet.name} → ${v.toWallet!.name}';
  return SavedSummary(
    title: note.isEmpty ? name : note,
    meta: [if (note.isNotEmpty) name, wallet, savedWhen(t.date, today)].join(' · '),
    amountLabel: switch (t.type) {
      TxType.expense => rupiah(-t.amount),
      TxType.income => rupiah(t.amount, sign: true),
      TxType.transfer => rupiah(t.amount),
    },
    income: t.type == TxType.income,
    icon: transfer ? BrutalIcons.transfer : categoryIconOf(category?.icon ?? ''),
    color: category != null ? colorFromHex(category.color) : AppColors.sky,
  );
}

final savedSummaryProvider = Provider.autoDispose.family<AsyncValue<SavedSummary?>, int>((ref, txId) {
  final today = ref.watch(todayProvider);
  return ref.watch(transactionProvider(txId)).whenData((v) => v == null ? null : savedSummaryOf(v, today));
});

// ─── Status budget ───────────────────────────────────────────────────────

/// Isi baris budget di kartu Tersimpan.
@immutable
class SavedBudget {
  const SavedBudget({
    required this.title,
    required this.chipLabel,
    required this.chipColor,
    required this.tone,
    required this.progress,
    required this.detail,
  });

  /// "Budget makan masih aman".
  final String title;
  final String chipLabel;
  final Color chipColor;
  final BrutalProgressTone tone;
  final double progress;

  /// "Rp 420.000 terpakai dari Rp 500.000" (label pembaca layar progress).
  final String detail;
}

SavedBudget savedBudgetOf(BudgetUsage u) {
  final name = u.category.name.toLowerCase();
  final (title, chip, color, tone) = switch (u.status) {
    BudgetStatus.aman => ('Budget $name masih aman', 'AMAN', AppColors.mint, BrutalProgressTone.safe),
    BudgetStatus.hatiHati => ('Budget $name hati-hati', '${u.percent}%', AppColors.peach, BrutalProgressTone.warning),
    BudgetStatus.jebol => ('Budget $name jebol!', 'JEBOL', AppColors.red, BrutalProgressTone.danger),
  };
  return SavedBudget(
    title: title,
    chipLabel: chip,
    chipColor: color,
    tone: tone,
    progress: u.progress,
    detail: '${rupiah(u.spent)} terpakai dari ${rupiah(u.limit)}',
  );
}

/// Budget kategori transaksi di periode budget yang memuat tanggalnya
/// (mis. 28 Nov setelah gaji → periode Desember); null kalau transfer,
/// pemasukan, tanpa kategori, atau kategorinya belum punya budget.
final savedBudgetProvider = Provider.autoDispose.family<SavedBudget?, int>((ref, txId) {
  final t = ref.watch(transactionProvider(txId)).valueOrNull?.tx;
  final categoryId = t?.categoryId;
  if (t == null || t.type != TxType.expense || categoryId == null) return null;
  final budgets = ref.watch(budgetsForDateProvider(t.date)).valueOrNull ?? const <BudgetUsage>[];
  for (final u in budgets) {
    if (u.category.id == categoryId) return savedBudgetOf(u);
  }
  return null;
});

// ─── Navigasi ────────────────────────────────────────────────────────────

/// Ganti layar Catat dengan Tersimpan untuk transaksi [txId] (tidak menumpuk).
void openSavedScreen(BuildContext context, int txId) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.pushReplacement(AppRoutes.saved(txId));
    return;
  }
  Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => SavedScreen(txId: txId)));
}

/// Tersimpan → Beranda (tombol, back sistem, dan auto-kembali).
void leaveSavedToHome(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.go(AppRoutes.home);
    return;
  }
  Navigator.of(context).popUntil((r) => r.isFirst);
}

/// Tersimpan → Catat baru (menggantikan Tersimpan).
void openAddAgain(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.pushReplacement(AppRoutes.add);
    return;
  }
  Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const AddScreen()));
}
