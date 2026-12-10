// Logika tab Budget (PRD §6.9, §5): tampilan status per ambang, kalimat
// Dompi, aksi atur/hapus limit & salin dari bulan lalu. Widget Budget hanya
// membaca provider data-layer (budget_providers.dart) & helper di file ini.
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app_router.dart' show AppRoutes;
import '../../core/theme.dart';
import '../../core/widgets/widgets.dart' show BrutalProgressTone, DompiMood;
import '../../data/budget_providers.dart';

// ─── Tab & URL ───────────────────────────────────────────────────────────

/// Tab di layar Budget & Target.
enum BudgetTab { budget, target }

/// Nama query tab: `/budget?tab=target` membuka tab Target langsung.
const budgetTabParam = 'tab';

/// Lokasi layar Budget & Target dengan tab [tab] terbuka.
String budgetTabLocation(BudgetTab tab) => '${AppRoutes.budget}?$budgetTabParam=${tab.name}';

/// Tab yang diminta [uri] (`/budget?tab=...`); null kalau bukan layar ini
/// atau tanpa parameter tab yang dikenal.
BudgetTab? budgetTabFromUri(Uri uri) {
  if (uri.path != AppRoutes.budget) return null;
  final name = uri.queryParameters[budgetTabParam];
  for (final t in BudgetTab.values) {
    if (t.name == name) return t;
  }
  return null;
}

// ─── Tampilan ────────────────────────────────────────────────────────────

/// Kalimat Dompi di atas tab: ekspresi, isi balon, warna balon.
class DompiTalk {
  const DompiTalk({required this.mood, required this.text, required this.color});
  final DompiMood mood;
  final String text;
  final Color color;
}

/// Chip & warna progress satu budget. Status tidak cuma warna: selalu ada
/// teks chip (AMAN / 82% / JEBOL).
class BudgetStatusLook {
  const BudgetStatusLook(this.label, this.chipColor, this.tone);
  final String label;
  final Color chipColor;
  final BrutalProgressTone tone;
}

BudgetStatusLook budgetStatusLook(BudgetUsage u) => switch (u.status) {
      BudgetStatus.aman => const BudgetStatusLook('AMAN', AppColors.mint, BrutalProgressTone.safe),
      BudgetStatus.hatiHati => BudgetStatusLook('${u.percent}%', AppColors.peach, BrutalProgressTone.warning),
      BudgetStatus.jebol => const BudgetStatusLook('JEBOL', AppColors.red, BrutalProgressTone.danger),
    };

/// Nama bulan kartu budget, mis. "Desember".
String budgetMonthLabel(BudgetOverview o) => DateFormat('MMMM', 'id').format(o.monthStart);

/// "sisa 23 hari" (termasuk hari ini).
String budgetDaysLabel(BudgetOverview o) => o.isCurrentMonth ? 'sisa ${o.remainingDays} hari' : 'bulan lalu';

/// "Rp 1.175.000 dari Rp 1.400.000".
String budgetUsageLine(BudgetUsage u) => '${rupiah(u.spent)} dari ${rupiah(u.limit)}';

/// Sisa per hari (PRD §5) atau kelebihan kalau jebol.
String budgetDailyLine(BudgetUsage u, BudgetOverview o) {
  if (u.overspent > 0) return 'Kelebihan ${rupiah(u.overspent)} dari limit';
  if (!o.isCurrentMonth) return 'Sisa ${rupiah(u.remaining)}';
  return 'Jatah ${rupiah(u.dailyAllowance)} per hari';
}

/// Balon Dompi tab Budget: panik kalau ada yang jebol (PRD §6.9).
DompiTalk budgetTalk(BudgetOverview o) {
  if (o.hasJebol) {
    final jebol = o.jebol;
    final top = jebol.first;
    final more = jebol.length > 1 ? ' ${jebol.length - 1} budget lain juga jebol.' : '';
    return DompiTalk(
      mood: DompiMood.panic,
      text: 'Waduh! Budget ${top.category.name.toLowerCase()} udah jebol ${rupiah(top.overspent)}.$more',
      color: AppColors.peach,
    );
  }
  if (o.isEmpty) {
    return const DompiTalk(
      mood: DompiMood.happy,
      text: 'Belum ada budget bulan ini. Atur limit biar jajan nggak kebablasan!',
      color: AppColors.mint,
    );
  }
  final worst = o.worst!;
  if (worst.status == BudgetStatus.hatiHati) {
    return DompiTalk(
      mood: DompiMood.happy,
      text: 'Budget ${worst.category.name.toLowerCase()} udah ${worst.percent}%. Pelan-pelan ya!',
      color: AppColors.butter,
    );
  }
  return DompiTalk(
    mood: DompiMood.happy,
    text: 'Semua budget aman. Sisa ${rupiah(o.totalRemaining)} buat ${o.remainingDays} hari lagi.',
    color: AppColors.mint,
  );
}

// ─── Aksi ────────────────────────────────────────────────────────────────

final budgetControllerProvider = Provider((ref) => BudgetController(ref));

class BudgetController {
  BudgetController(this._ref);
  final Ref _ref;

  BudgetRepository get _repo => _ref.read(budgetRepositoryProvider);

  /// Atur limit [categoryId] di bulan [month]. Mengembalikan pesan error
  /// (siap tampil) atau null kalau berhasil.
  Future<String?> setLimit({required int? categoryId, required String month, required int amount}) async {
    if (categoryId == null) return 'Pilih kategorinya dulu ya.';
    try {
      await _repo.setLimit(categoryId: categoryId, month: month, limitAmount: amount);
      return null;
    } on DataException catch (e) {
      return e.message;
    }
  }

  Future<void> deleteLimit({required int categoryId, required String month}) =>
      _repo.deleteLimit(categoryId: categoryId, month: month);

  /// "Salin dari bulan lalu" → pesan snackbar.
  Future<String> copyFromPrevious(String month) async {
    try {
      final n = await _repo.copyFromPreviousMonth(month);
      return n == 0 ? 'Nggak ada budget bulan lalu yang bisa disalin.' : '$n budget bulan lalu disalin.';
    } on DataException catch (e) {
      return e.message;
    }
  }
}
